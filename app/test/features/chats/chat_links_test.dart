// A web link, a phone number and a 7 or 8 digit UID in a message are tappable; any other number is plain text that is only copied.

import 'package:dartz/dartz.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:general/src/core/base/base_repository.dart';
import 'package:general/src/core/base/base_response.dart';
import 'package:general/src/core/base/places.dart';
import 'package:general/src/core/entities/user_entity.dart';
import 'package:general/src/core/ui/app_linked_text.dart';
import 'package:general/src/core/index.dart';
import 'package:general/src/features/chats/common/chat_text.dart';
import 'package:general/src/features/chats/common/text_links.dart';
import 'package:general/src/features/user_search/data/model/search_model.dart';
import 'package:general/src/features/user_search/domain/search_parameter.dart';
import 'package:general/src/features/user_search/domain/use_case/search_use_case.dart';

class _Search extends Fake implements SearchUseCase {
  final List<String> asked = [];
  List<UserEntity> answer = const [];

  @override
  ResultFuture<BaseResponse<SearchModel>> call(SearchParameter params) async {
    asked.add(params.keyWord);
    return Right(BaseResponse(success: true, message: '', data: SearchModel(users: answer)));
  }
}

/// The words of the bubble: the text the kit draws inside its linked text (the toggle has its own Text).
final _words = find.descendant(of: find.byType(AppLinkedText), matching: find.byType(Text));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('what is tappable', () {
    List<String> links(String t) => [for (final s in ChatTextLinks.find(t)) s.text];

    test('http and https links, with the trailing full stop left out', () {
      expect(links('see https://example.com/a?b=1. ok'), ['https://example.com/a?b=1']);
      expect(links('http://example.com and www.example.org'), ['http://example.com', 'www.example.org']);
    });

    test('other schemes are not links', () {
      expect(ChatTextLinks.find('javascript:alert(1) ftp://example.com intent://x'), isEmpty);
    });

    test('a phone number is tappable: with the plus, with a leading zero, or a long run of digits', () {
      for (final text in ['+966 50 123 4567', '0501234567', '201001234567']) {
        final found = ChatTextLinks.find('call $text now');
        expect(found.map((s) => s.kind), [ChatLinkKind.phone], reason: text);
        expect(found.single.text, text);
      }
    });

    test('7 or 8 digits not starting with 0 is a UID: tappable', () {
      for (final text in ['9000001', '12345678']) {
        final found = ChatTextLinks.find('my id is $text thanks');
        expect(found.map((s) => s.kind), [ChatLinkKind.id], reason: text);
        expect(found.single.text, text);
      }
    });

    test('any other number is plain text: nothing to tap', () {
      for (final text in ['1234', '١٢٣٤٥٦٧', 'room 99887', '123456', 'id 123456789', '0123456', '1234 567']) {
        expect(ChatTextLinks.find(text), isEmpty, reason: text);
      }
    });

    test('digits inside a link are part of the link', () {
      expect(links('https://example.com/p/9000001'), ['https://example.com/p/9000001']);
    });
  });

  group('drawing', () {
    Future<TextSpan> spanOf(WidgetTester tester, String text) async {
      await tester.pumpWidget(ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, __) => MaterialApp(home: Scaffold(body: Center(child: ChatText(text)))),
      ));
      return tester.widget<Text>(_words).textSpan! as TextSpan;
    }

    testWidgets('a link is another colour and underlined', (tester) async {
      final span = await spanOf(tester, 'https://example.com');
      final link = span.children!.single as TextSpan;
      expect(link.style!.color, AppRole.accentText);
      expect(link.style!.decoration, TextDecoration.underline);
    });

    testWidgets('a phone and a UID are tappable parts, a short number next to them is not', (tester) async {
      final span = await spanOf(tester, 'call +966501234567 or uid 9000001 or room 99887');
      final tappable = [for (final s in span.children!.whereType<TextSpan>()) if (s.recognizer != null) s.text];
      expect(tappable, ['+966501234567', '9000001']);
    });
  });

  group('a UID tap', () {
    late _Search search;
    final opened = <Object?>[];

    setUp(() async {
      await di.reset();
      Places.clear();
      opened.clear();
      search = _Search();
      di.registerSingleton<SearchUseCase>(search);
      Places.register(
        'user.open',
        PlaceEntry(id: 'profile', data: {
          'call': (Map<String, Object?> args) async {
            opened.add(args['userId']);
            return <String, Object?>{};
          },
        }),
      );
    });

    tearDown(() async {
      Places.clear();
      await di.reset();
    });

    Future<void> draw(WidgetTester tester) => tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(
            home: Scaffold(body: Center(child: ChatText('call 9000001 or room 99887 or +966501234567'))),
          ),
        ));

    Future<void> tapUid(WidgetTester tester) async {
      final span = tester.widget<Text>(_words).textSpan! as TextSpan;
      final uid = span.children!.whereType<TextSpan>().firstWhere((s) => s.text == '9000001');
      (uid.recognizer! as TapGestureRecognizer).onTap!();
      await tester.pumpAndSettle();
    }

    testWidgets('drawing the bubble makes no request', (tester) async {
      await draw(tester);
      expect(search.asked, isEmpty);
    });

    testWidgets('one request when tapped, and a found user opens the profile', (tester) async {
      search.answer = [UserEntity(id: 9000001, name: 'Mona')];
      await draw(tester);
      await tapUid(tester);
      expect(search.asked, ['9000001']);
      expect(opened, ['9000001']);
    });

    testWidgets('a missing user shows a light message and opens nothing', (tester) async {
      await draw(tester);
      await tapUid(tester);
      expect(search.asked, ['9000001']);
      expect(opened, isEmpty);
      expect(find.text('No user has this ID'), findsOneWidget);
    });
  });
}
