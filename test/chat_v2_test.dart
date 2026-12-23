import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiromeda/core/theme/shiromeda_palette.dart';
import 'package:shiromeda/features/messages/screens/chat_settings_screen.dart';
import 'package:shiromeda/features/messages/screens/inbox_screen.dart';
import 'package:shiromeda/features/messages/widgets/chat_media_widgets.dart';
import 'package:shiromeda/models/chat_models.dart';
import 'package:shiromeda/models/product_model.dart';
import 'package:shiromeda/providers/chat_provider.dart';

class _TestInboxNotifier extends InboxNotifier {
  _TestInboxNotifier(this._initial);
  final InboxState _initial;

  @override
  InboxState build() => _initial;

  @override
  Future<void> loadConversations() async {}

  @override
  Future<void> refreshUnreadCount() async {}

  @override
  void setFilter(InboxFilter filter) {
    state = state.copyWith(filter: filter);
  }
}

class _TestChatPrivacyNotifier extends ChatPrivacyNotifier {
  _TestChatPrivacyNotifier(this._initial);
  final ChatPrivacySettings _initial;

  @override
  AsyncValue<ChatPrivacySettings> build() => AsyncValue.data(_initial);

  @override
  Future<void> updateSettings(ChatPrivacySettings next) async {
    state = AsyncValue.data(next);
  }
}

void main() {
  group('Chat v2 Models & Media Helpers', () {
    test('parses message reactions, pin, edit timestamp, and media types', () {
      final msg = ChatMessageModel.fromJson({
        'id': 'msg-1',
        'conversationId': 'conv-1',
        'senderId': 'u-1',
        'messageType': 'voice',
        'messageText': 'Voice message',
        'isPinned': true,
        'forwardedFromId': 'msg-0',
        'editedAt': '2026-12-23T12:00:00.000Z',
        'createdAt': '2026-12-23T11:55:00.000Z',
        'attachments': [
          {
            'fileUrl': '/uploads/chat/voice.m4a',
            'fileType': 'audio/mp4',
            'fileSize': 24500,
            'durationSeconds': 14,
          },
          {
            'fileUrl': '/uploads/chat/invoice.pdf',
            'fileType': 'application/pdf',
            'fileSize': 102400,
            'fileName': 'receipt.pdf',
          },
        ],
        'reactions': [
          {'reaction': '👍', 'count': 2, 'reactedByMe': true},
          {'reaction': '❤️', 'count': 1, 'reactedByMe': false},
        ],
      });

      expect(msg.isPinned, isTrue);
      expect(msg.isEdited, isTrue);
      expect(msg.isForwarded, isTrue);
      expect(msg.reactions.length, 2);
      expect(msg.reactions.first.reactedByMe, isTrue);
      expect(msg.attachments[0].isVoice, isTrue);
      expect(msg.attachments[0].durationSeconds, 14);
      expect(msg.attachments[1].isDocument, isTrue);
      expect(msg.attachments[1].displayFileName, 'receipt.pdf');
    });

    test('parses conversation pin, markedUnread, and product availability', () {
      final conv = ConversationModel.fromJson({
        'id': 'conv-99',
        'buyerId': 'b-1',
        'vendorId': 'v-1',
        'productId': 'p-1',
        'isPinned': true,
        'markedUnread': true,
        'unreadCount': 3,
        'otherParticipant': {
          'id': 'v-1',
          'fullName': 'Mimi Cultural Wear',
          'isVerified': true,
          'isOnline': true,
        },
        'product': {
          'id': 'p-1',
          'title': 'Royal Gondar Kemis',
          'price': 1500,
          'listingType': 'RENT',
          'rentPeriod': 'day',
          'status': 'active',
          'availabilityStatus': 'available',
        },
      });

      expect(conv.isPinned, isTrue);
      expect(conv.markedUnread, isTrue);
      expect(conv.product?.listingType, ListingType.rent);
      expect(conv.product?.availabilityLabel, 'Available');
      expect(InboxFilter.values.map((f) => f.value), [
        'all',
        'unread',
        'rent',
        'buy',
        'archived',
      ]);
    });

    test('formatters handle chat durations and file sizes accurately', () {
      expect(formatChatDuration(75), '1:15');
      expect(formatChatDuration(5), '0:05');
      expect(formatFileSize(1536), '2 KB');
      expect(formatFileSize(2 * 1024 * 1024), '2.0 MB');
    });
  });

  group('Chat v2 Screens', () {
    testWidgets('InboxScreen renders Rent/Buy filters and pinned conversation', (
      tester,
    ) async {
      final state = InboxState(
        unreadTotal: 2,
        conversations: [
          ConversationModel(
            id: 'c-1',
            buyerId: 'b-1',
            vendorId: 'v-1',
            productId: 'p-1',
            isPinned: true,
            unreadCount: 2,
            lastMessageText: 'Is Saturday available for rental?',
            lastMessageAt: DateTime.now(),
            otherParticipant: const ChatParticipant(
              id: 'v-1',
              fullName: 'Abebe Weaver',
              isVerified: true,
              isOnline: true,
            ),
            product: const ChatProductSummary(
              id: 'p-1',
              title: 'Handwoven Netela',
              price: 900,
              listingType: ListingType.rent,
              rentPeriod: 'day',
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inboxProvider.overrideWith(() => _TestInboxNotifier(state)),
          ],
          child: MaterialApp(
            theme: ThemeData(extensions: const [ShiromedaPalette.light]),
            home: const InboxScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Rent'), findsWidgets);
      expect(find.text('Buy'), findsOneWidget);
      expect(find.text('Abebe Weaver'), findsOneWidget);
      expect(find.text('Is Saturday available for rental?'), findsOneWidget);
      expect(find.byIcon(Icons.push_pin_rounded), findsOneWidget);
    });

    testWidgets('ChatSettingsScreen supports Dark Mode and privacy toggles', (
      tester,
    ) async {
      const initial = ChatPrivacySettings(
        showOnlineStatus: true,
        showLastSeen: false,
        readReceiptsEnabled: true,
        allowMessagesFrom: 'everyone',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatPrivacyProvider
                .overrideWith(() => _TestChatPrivacyNotifier(initial)),
          ],
          child: MaterialApp(
            theme: ThemeData.dark().copyWith(
              extensions: const [ShiromedaPalette.dark],
            ),
            home: const ChatSettingsScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Chat & Privacy Settings'), findsOneWidget);
      expect(find.text('Show Online Status'), findsOneWidget);
      expect(find.text('Show Last Seen'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Saved Quick Replies'), 200);
      expect(find.text('Saved Quick Replies'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Blocked Accounts'), 200);
      expect(find.text('Blocked Accounts'), findsOneWidget);
    });
  });
}
