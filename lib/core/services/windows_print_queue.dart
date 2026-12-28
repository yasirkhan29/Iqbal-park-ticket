import 'dart:ffi';
import 'dart:io' show Platform;

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

/// One job in the Windows print spooler.
class SpoolJob {
  const SpoolJob({
    required this.id,
    required this.document,
    required this.status,
    this.pagesPrinted = 0,
  });

  final int id;
  final String document;
  final int status;

  /// Pages (slips) the spooler has sent to the printer so far.
  final int pagesPrinted;

  bool get hasError => status & WindowsPrintQueue.jobErrorMask != 0;

  /// Sent completely (stays listed when the printer has "Keep printed
  /// documents" on) or being removed — either way, no longer pending.
  bool get isFinished => status & WindowsPrintQueue.jobFinishedMask != 0;
}

/// Printer status + its queued jobs, read in one go.
class SpoolSnapshot {
  const SpoolSnapshot({required this.printerStatus, required this.jobs});

  final int printerStatus;
  final List<SpoolJob> jobs;

  /// Human message when the printer is in an error state, else null.
  String? get printerProblem =>
      WindowsPrintQueue.describePrinterStatus(printerStatus);
}

/// Reads / cancels jobs in the Windows spooler (winspool.drv).
///
/// Used to send big ticket batches in small jobs and wait for each one to
/// leave the queue, so a paper-out or power cut never makes Windows restart
/// a 1000-ticket job from the first ticket.
abstract final class WindowsPrintQueue {
  // JOB_STATUS_* (winspool.h)
  static const int _jobError = 0x2;
  static const int _jobOffline = 0x20;
  static const int _jobPaperOut = 0x40;
  static const int _jobBlockedDevq = 0x200;
  static const int _jobUserIntervention = 0x400;
  static const int _jobDeleting = 0x4;
  static const int _jobPrinted = 0x80;
  static const int _jobDeleted = 0x100;
  static const int _jobComplete = 0x1000;
  static const int jobFinishedMask =
      _jobDeleting | _jobPrinted | _jobDeleted | _jobComplete;
  static const int jobErrorMask = _jobError |
      _jobOffline |
      _jobPaperOut |
      _jobBlockedDevq |
      _jobUserIntervention;

  // PRINTER_STATUS_* (winspool.h)
  static const int _prnError = 0x2;
  static const int _prnPaperJam = 0x8;
  static const int _prnPaperOut = 0x10;
  static const int _prnPaperProblem = 0x40;
  static const int _prnOffline = 0x80;
  static const int _prnNotAvailable = 0x1000;
  static const int _prnUserIntervention = 0x100000;
  static const int _prnDoorOpen = 0x400000;

  static const int _jobControlDelete = 5;

  static bool get supported => Platform.isWindows;

  static String? describePrinterStatus(int status) {
    if (status & _prnPaperOut != 0) return 'Printer paper roll is finished';
    if (status & _prnPaperJam != 0) return 'Printer paper is jammed';
    if (status & _prnPaperProblem != 0) return 'Printer paper problem';
    if (status & _prnDoorOpen != 0) return 'Printer cover is open';
    if (status & (_prnOffline | _prnNotAvailable) != 0) {
      return 'Printer is off or disconnected';
    }
    if (status & (_prnError | _prnUserIntervention) != 0) {
      return 'Printer error';
    }
    return null;
  }

  static String describeJobStatus(int status) {
    if (status & _jobPaperOut != 0) return 'Printer paper roll is finished';
    if (status & _jobOffline != 0) return 'Printer is off or disconnected';
    return 'Printer error';
  }

  /// Null when the printer cannot be opened (renamed, removed, not Windows).
  static SpoolSnapshot? read(String printerName) {
    if (!supported || printerName.trim().isEmpty) return null;
    final Pointer<Utf16> name = printerName.toNativeUtf16();
    final Pointer<IntPtr> handle = calloc<IntPtr>();
    try {
      if (OpenPrinter(name, handle, nullptr) == 0) return null;
      final int h = handle.value;
      try {
        return SpoolSnapshot(
          printerStatus: _printerStatus(h),
          jobs: _jobs(h),
        );
      } finally {
        ClosePrinter(h);
      }
    } finally {
      free(name);
      free(handle);
    }
  }

  /// Removes a job so the spooler does not re-send it when the printer
  /// comes back (that is what re-printed whole batches).
  static bool deleteJob(String printerName, int jobId) {
    if (!supported) return false;
    final Pointer<Utf16> name = printerName.toNativeUtf16();
    final Pointer<IntPtr> handle = calloc<IntPtr>();
    try {
      if (OpenPrinter(name, handle, nullptr) == 0) return false;
      final int h = handle.value;
      try {
        return SetJob(h, jobId, 0, nullptr, _jobControlDelete) != 0;
      } finally {
        ClosePrinter(h);
      }
    } finally {
      free(name);
      free(handle);
    }
  }

  static int _printerStatus(int h) {
    final Pointer<Uint32> needed = calloc<Uint32>();
    try {
      GetPrinter(h, 2, nullptr, 0, needed);
      if (needed.value == 0) return 0;
      final Pointer<Uint8> buf = calloc<Uint8>(needed.value);
      try {
        if (GetPrinter(h, 2, buf, needed.value, needed) == 0) return 0;
        return buf.cast<PRINTER_INFO_2>().ref.Status;
      } finally {
        free(buf);
      }
    } finally {
      free(needed);
    }
  }

  static List<SpoolJob> _jobs(int h) {
    final Pointer<Uint32> needed = calloc<Uint32>();
    final Pointer<Uint32> returned = calloc<Uint32>();
    try {
      EnumJobs(h, 0, 999, 1, nullptr, 0, needed, returned);
      if (needed.value == 0) return const <SpoolJob>[];
      final Pointer<Uint8> buf = calloc<Uint8>(needed.value);
      try {
        if (EnumJobs(h, 0, 999, 1, buf, needed.value, needed, returned) ==
            0) {
          return const <SpoolJob>[];
        }
        final Pointer<JOB_INFO_1> infos = buf.cast<JOB_INFO_1>();
        return <SpoolJob>[
          for (int i = 0; i < returned.value; i++)
            SpoolJob(
              id: infos[i].JobId,
              document: infos[i].pDocument == nullptr
                  ? ''
                  : infos[i].pDocument.toDartString(),
              status: infos[i].Status,
              pagesPrinted: infos[i].PagesPrinted,
            ),
        ];
      } finally {
        free(buf);
      }
    } finally {
      free(needed);
      free(returned);
    }
  }
}
