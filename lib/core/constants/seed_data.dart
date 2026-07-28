import 'package:flutter/material.dart';

import '../../models/app_enums.dart';
import '../../models/branch.dart';
import '../../models/category.dart';
import '../../models/denomination.dart';
import '../../models/item.dart';
import '../../models/ride_info.dart';
import '../../models/staff_user.dart';
import '../../models/ticket_settings.dart';

/// Static demo data that stands in for the backend API. In production these
/// lists come from server endpoints.
class SeedData {
  static const List<Branch> branches = <Branch>[
    Branch(
      id: 'br-1',
      name: 'Iqbal Park - Main',
      city: 'Lahore',
      address: 'Circular Rd, Lahore',
      phone: '042-11122233',
    ),
    Branch(
      id: 'br-2',
      name: 'Iqbal Park - Family Zone',
      city: 'Lahore',
      address: 'Fort Rd, Lahore',
      phone: '042-44455566',
    ),
  ];

  static const List<StaffUser> users = <StaffUser>[
    StaffUser(
      id: 'u-1',
      username: 'admin',
      displayName: 'Super Admin',
      role: 'Admin',
      branchId: 'br-1',
    ),
    StaffUser(
      id: 'u-2',
      username: 'counter1',
      displayName: 'Ali (Counter 1)',
      role: 'Counter',
      branchId: 'br-1',
    ),
    StaffUser(
      id: 'u-3',
      username: 'counter2',
      displayName: 'Sara (Counter 2)',
      role: 'Counter',
      branchId: 'br-2',
    ),
  ];

  static const List<ItemCategory> categories = <ItemCategory>[
    ItemCategory(id: 'cat-thrill', name: 'Thrill', accent: Color(0xFFFF6B6B)),
    ItemCategory(id: 'cat-family', name: 'Family', accent: Color(0xFF5CD6FF)),
    ItemCategory(id: 'cat-kids', name: 'Kids', accent: Color(0xFFAF7CFF)),
    ItemCategory(id: 'cat-water', name: 'Water', accent: Color(0xFF45D483)),
    ItemCategory(id: 'cat-combo', name: 'Combo', accent: Color(0xFFFFB155)),
    ItemCategory(id: 'cat-entry', name: 'Entry', accent: Color(0xFF86C7E7)),
  ];

  /// Long list to demonstrate the compact grid handling many rides at once.
  static const List<Item> items = <Item>[
    Item(
      id: 'it-1',
      name: 'Roller Coaster',
      categoryId: 'cat-thrill',
      price: 500,
      accent: Color(0xFFFF6B6B),
      imageUrl:
          'https://images.unsplash.com/photo-1563906267088-b029e7101114?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-2',
      name: 'Drop Tower',
      categoryId: 'cat-thrill',
      price: 400,
      accent: Color(0xFFFF6B6B),
      imageUrl:
          'https://images.unsplash.com/photo-1509023464722-18d9963932df?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-3',
      name: 'Pirate Ship',
      categoryId: 'cat-thrill',
      price: 350,
      accent: Color(0xFFFF6B6B),
      imageUrl:
          'https://images.unsplash.com/photo-1558618666-fcd25c85cd64?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-4',
      name: 'Spin Rocket',
      categoryId: 'cat-thrill',
      price: 300,
      accent: Color(0xFFFF6B6B),
      imageUrl:
          'https://images.unsplash.com/photo-1513889961551-628c1e5e2ee9?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-5',
      name: 'Bungee Jump',
      categoryId: 'cat-thrill',
      price: 800,
      accent: Color(0xFFFF6B6B),
      imageUrl:
          'https://images.unsplash.com/photo-1527482797697-8795b3a50a67?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-6',
      name: 'Ferris Wheel',
      categoryId: 'cat-family',
      price: 250,
      accent: Color(0xFF5CD6FF),
      imageUrl:
          'https://images.unsplash.com/photo-1465788157367-4c6d3b0a0f0b?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-7',
      name: 'Bumper Cars',
      categoryId: 'cat-family',
      price: 200,
      accent: Color(0xFF5CD6FF),
      imageUrl:
          'https://images.unsplash.com/photo-1509030450996-dd1a26cea74d?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-8',
      name: 'Carousel',
      categoryId: 'cat-family',
      price: 150,
      accent: Color(0xFF5CD6FF),
      imageUrl:
          'https://images.unsplash.com/photo-1470229722913-7c0e2dbbafd3?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-9',
      name: 'Mini Golf',
      categoryId: 'cat-family',
      price: 220,
      accent: Color(0xFF5CD6FF),
      imageUrl:
          'https://images.unsplash.com/photo-1593111774240-d529f12cf4bb?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-10',
      name: 'Sky Wheel',
      categoryId: 'cat-family',
      price: 300,
      accent: Color(0xFF5CD6FF),
      imageUrl:
          'https://images.unsplash.com/photo-1533174072545-7a4b6ad7a6c3?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-11',
      name: 'Kids Train',
      categoryId: 'cat-kids',
      price: 100,
      accent: Color(0xFFAF7CFF),
      imageUrl:
          'https://images.unsplash.com/photo-1474487548417-781cb71495f3?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-12',
      name: 'Kids Swing',
      categoryId: 'cat-kids',
      price: 80,
      accent: Color(0xFFAF7CFF),
      imageUrl:
          'https://images.unsplash.com/photo-1503454537195-1dcabb73ffb9?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-13',
      name: 'Kids Coaster',
      categoryId: 'cat-kids',
      price: 120,
      accent: Color(0xFFAF7CFF),
      imageUrl:
          'https://images.unsplash.com/photo-1578662996442-48f60103fc96?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-14',
      name: 'Merry Go Round',
      categoryId: 'cat-kids',
      price: 90,
      accent: Color(0xFFAF7CFF),
      imageUrl:
          'https://images.unsplash.com/photo-1509099863731-ef4b653f5c7c?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-15',
      name: 'Baby Boat',
      categoryId: 'cat-kids',
      price: 70,
      accent: Color(0xFFAF7CFF),
      imageUrl:
          'https://images.unsplash.com/photo-1544551763-46a013bb70d5?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-16',
      name: 'Water Slide',
      categoryId: 'cat-water',
      price: 350,
      accent: Color(0xFF45D483),
      imageUrl:
          'https://images.unsplash.com/photo-1562778612-e1e0cda99116?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-17',
      name: 'Wave Pool',
      categoryId: 'cat-water',
      price: 400,
      accent: Color(0xFF45D483),
      imageUrl:
          'https://images.unsplash.com/photo-1576013551627-0cc20b96c2a7?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-18',
      name: 'Splash Zone',
      categoryId: 'cat-water',
      price: 250,
      accent: Color(0xFF45D483),
      imageUrl:
          'https://images.unsplash.com/photo-1530541930197-ff16d911f1cf?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-19',
      name: 'Aqua Loop',
      categoryId: 'cat-water',
      price: 500,
      accent: Color(0xFF45D483),
      imageUrl:
          'https://images.unsplash.com/photo-1582719508461-905c673771fd?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-20',
      name: 'Combo A (3 rides)',
      categoryId: 'cat-combo',
      price: 800,
      accent: Color(0xFFFFB155),
      imageUrl:
          'https://images.unsplash.com/photo-1513889961551-628c1e5e2ee9?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-21',
      name: 'Combo B (5 rides)',
      categoryId: 'cat-combo',
      price: 1200,
      accent: Color(0xFFFFB155),
      imageUrl:
          'https://images.unsplash.com/photo-1563906267088-b029e7101114?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-22',
      name: 'Combo Family',
      categoryId: 'cat-combo',
      price: 1800,
      accent: Color(0xFFFFB155),
      imageUrl:
          'https://images.unsplash.com/photo-1465788157367-4c6d3b0a0f0b?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-23',
      name: 'Combo VIP',
      categoryId: 'cat-combo',
      price: 2500,
      accent: Color(0xFFFFB155),
      imageUrl:
          'https://images.unsplash.com/photo-1540575467063-178a50c2df87?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-24',
      name: 'Park Entry - Adult',
      categoryId: 'cat-entry',
      price: 200,
      accent: Color(0xFF86C7E7),
      imageUrl:
          'https://images.unsplash.com/photo-1506905925346-21bda4d32df4?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-25',
      name: 'Park Entry - Child',
      categoryId: 'cat-entry',
      price: 100,
      accent: Color(0xFF86C7E7),
      imageUrl:
          'https://images.unsplash.com/photo-1503454537195-1dcabb73ffb9?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-26',
      name: 'Park Entry - Senior',
      categoryId: 'cat-entry',
      price: 150,
      accent: Color(0xFF86C7E7),
      imageUrl:
          'https://images.unsplash.com/photo-1447752875215-b2761acb3c5d?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-27',
      name: 'Park Entry - Group',
      categoryId: 'cat-entry',
      price: 1500,
      accent: Color(0xFF86C7E7),
      imageUrl:
          'https://images.unsplash.com/photo-1529156069898-49953e39b3ac?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-28',
      name: 'Season Pass',
      categoryId: 'cat-entry',
      price: 5000,
      accent: Color(0xFF86C7E7),
      imageUrl:
          'https://images.unsplash.com/photo-1558618666-fcd25c85cd64?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-29',
      name: 'VIP Lounge',
      categoryId: 'cat-entry',
      price: 3000,
      accent: Color(0xFF86C7E7),
      imageUrl:
          'https://images.unsplash.com/photo-1566073771259-6a8506099945?w=200&h=200&fit=crop',
    ),
    Item(
      id: 'it-30',
      name: 'Parking Pass',
      categoryId: 'cat-entry',
      price: 50,
      accent: Color(0xFF86C7E7),
      imageUrl:
          'https://images.unsplash.com/photo-1506521781263-d8422e82f27a?w=200&h=200&fit=crop',
    ),
  ];

  static const TicketSettings ticketSettings = TicketSettings(
    parkName: 'Iqbal Park',
    address: 'Circular Rd, Lahore',
    phone: '042-11122233',
    footerLine1: 'Thank you for visiting!',
    footerLine2: 'Keep ticket safe. Non-refundable.',
    currency: 'PKR',
    logoAssetPath: 'lib/assets/logoofpark.jpg',
  );

  /// Cash denominations used at closing. Ordered from largest to smallest.
  static const List<Denomination> denominations = <Denomination>[
    Denomination(value: 5000, label: 'Rs 5000'),
    Denomination(value: 1000, label: 'Rs 1000'),
    Denomination(value: 500, label: 'Rs 500'),
    Denomination(value: 100, label: 'Rs 100'),
    Denomination(value: 50, label: 'Rs 50'),
    Denomination(value: 20, label: 'Rs 20'),
    Denomination(value: 10, label: 'Rs 10'),
    Denomination(value: 5, label: 'Rs 5'),
  ];

  /// Legacy rides used by the old Booking / Rides / Park Tickets screens.
  static List<RideInfo> rides() {
    return <RideInfo>[
      const RideInfo(
        id: 'ride-1',
        name: 'Roller Coaster',
        category: 'Thrill Ride',
        price: 1200,
        capacity: 24,
        durationMinutes: 4,
        status: RideStatus.open,
        accent: Color(0xFF45D483),
      ),
      const RideInfo(
        id: 'ride-2',
        name: 'Ferris Wheel',
        category: 'Family Ride',
        price: 700,
        capacity: 32,
        durationMinutes: 10,
        status: RideStatus.open,
        accent: Color(0xFF5CD6FF),
      ),
      const RideInfo(
        id: 'ride-3',
        name: 'Drop Tower',
        category: 'Extreme Ride',
        price: 950,
        capacity: 16,
        durationMinutes: 3,
        status: RideStatus.maintenance,
        accent: Color(0xFFFFB155),
      ),
      const RideInfo(
        id: 'ride-4',
        name: 'Kids Train',
        category: 'Kids Zone',
        price: 450,
        capacity: 18,
        durationMinutes: 8,
        status: RideStatus.open,
        accent: Color(0xFFAF7CFF),
      ),
    ];
  }
}
