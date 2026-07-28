import 'app_enums.dart';

class BookingDraft {
  const BookingDraft({
    required this.rideId,
    required this.customerName,
    required this.adultCount,
    required this.childCount,
    required this.vipCount,
    required this.date,
    required this.timeSlot,
    required this.paymentMethod,
    required this.couponCode,
  });

  final String rideId;
  final String customerName;
  final int adultCount;
  final int childCount;
  final int vipCount;
  final DateTime date;
  final String timeSlot;
  final PaymentMethod paymentMethod;
  final String couponCode;
}
