import 'package:community/data/models/contact_model.dart';
import 'package:community/data/models/hospital_model.dart';
import 'package:community/data/repositories/contacts_repository.dart';
import 'package:community/data/repositories/hospitals_repository.dart';
import 'package:community/features/contacts/contacts_screen.dart';
import 'package:community/features/dashboard/screens/admin_contacts_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Contacts extends ContactsRepository {
  final categories = <ContactCategoryInfo>[
    const ContactCategoryInfo(code: 'Security', name: 'Security'),
    const ContactCategoryInfo(
      code: 'BusinessContacts',
      name: 'Business Contacts',
    ),
  ];
  final contacts = <CommunityContact>[
    const CommunityContact(
      id: 1,
      category: 'Security',
      name: 'Security Desk',
      phoneNumber: '0300 0000000',
    ),
  ];

  @override
  Future<List<ContactCategoryInfo>> fetchCategories() async => [...categories];

  @override
  Future<List<CommunityContact>> fetchContacts({String? category}) async => [
    ...contacts,
  ];

  @override
  Future<ContactCategoryInfo> createCategory(String name) async {
    final category = ContactCategoryInfo(code: 'custom-1', name: name);
    categories.add(category);
    return category;
  }

  @override
  Future<CommunityContact> create(CommunityContact contact) async {
    contacts.add(contact);
    return contact;
  }
}

class _Hospitals extends HospitalsRepository {
  @override
  Future<List<Hospital>> fetchHospitals() async => [];
}

void main() {
  testWidgets(
    'admin adds a category and contact; residents see both old and new entries',
    (tester) async {
      final repository = _Contacts();
      await tester.pumpWidget(
        MaterialApp(home: AdminContactsScreen(repository: repository)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Business Contacts'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Add category'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Local Shops');
      await tester.tap(find.widgetWithText(FilledButton, 'Add category'));
      await tester.pumpAndSettle();

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      final add = find.byTooltip('Add contact to Local Shops');
      await tester.scrollUntilVisible(add, 150);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.text('Local Shops'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Name'),
        'Example Shop',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Phone number (optional)'),
        '0300 0000001',
      );
      final save = find.text('Save Contact');
      await tester.scrollUntilVisible(
        save,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(repository.contacts.last.category, 'custom-1');

      await tester.pumpWidget(
        MaterialApp(
          home: ContactsScreen(
            contactsRepository: repository,
            hospitalsRepository: _Hospitals(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Security and Safety'), findsOneWidget);
      expect(find.text('Local Shops'), findsOneWidget);
      expect(find.text('Example Shop'), findsOneWidget);
      expect(find.text('Business Contacts'), findsNothing);
    },
  );
}
