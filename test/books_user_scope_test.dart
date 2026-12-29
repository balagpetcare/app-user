import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pranidoctor_user/features/books/data/books_api.dart';
import 'package:pranidoctor_user/features/books/state/books_store.dart';

/// Q4: notes, marks and the offline list belong to one user id. After A signs out, neither B nor A
/// signing back in can see A's marks, and the old un-tied key is never read.
class _NoNetwork implements BooksSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('marks do not cross accounts, and sign-out clears them', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final source = _NoNetwork();

    final store = BooksStore.ensure(source, prefs, userId: 'A');
    await store.addNote('book1', pdfPage: 3, text: 'A only');
    expect(store.notesOf('book1'), hasLength(1));
    // The mark is stored under the user's own key, never an un-tied one.
    expect(prefs.getString('books.marks.v2.A'), isNotNull);

    await store.signOutCleanup();
    expect(prefs.getString('books.marks.v2.A'), isNull);

    // Second account on the same phone sees nothing of the first.
    BooksStore.ensure(source, prefs, userId: 'B');
    expect(store.notesOf('book1'), isEmpty);

    // The first account signing back in finds its marks already cleared by sign-out.
    BooksStore.ensure(source, prefs, userId: 'A');
    expect(store.notesOf('book1'), isEmpty);
  });
}
