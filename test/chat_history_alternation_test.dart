import 'package:feiyang_pet_android/controllers/chat_controller.dart';
import 'package:feiyang_pet_android/models.dart';
import 'package:flutter_test/flutter_test.dart';

ChatMessage _user(int id, String text) =>
    ChatMessage(id: id, fromUser: true, text: text);
ChatMessage _assistant(int id, String text) =>
    ChatMessage(id: id, fromUser: false, text: text);

void main() {
  test('连续失败留下的两条相同 user 消息合并去重，变成单条 user', () {
    final out = ChatController.normalizeAlternatingHistory([
      _user(1, '今天天气怎么样'),
      _user(2, '今天天气怎么样'),
    ]);
    expect(out, hasLength(1));
    expect(out.single.fromUser, isTrue);
    expect(out.single.text, '今天天气怎么样');
  });

  test('连续不同 user 合并为一条，保证严格 user/assistant 交替', () {
    final out = ChatController.normalizeAlternatingHistory([
      _user(1, '第一个问题'),
      _assistant(2, '第一个回答'),
      _user(3, '失败的问题'),
      _user(4, '新问题'),
    ]);
    expect(out.map((m) => m.fromUser).toList(), [true, false, true]);
    expect(out[2].text, '失败的问题\n\n新问题');
  });

  test('丢弃空 assistant 后合并相邻 user；丢弃开头孤立 assistant', () {
    final out = ChatController.normalizeAlternatingHistory([
      _assistant(1, '孤立的回答'),
      _user(2, '问题一'),
      _assistant(3, '   '),
      _user(4, '问题二'),
      _assistant(5, '回答'),
      _user(6, '问题三'),
    ]);
    expect(out.map((m) => m.fromUser).toList(), [true, false, true]);
    expect(out.first.text, '问题一\n\n问题二');
    expect(out.last.text, '问题三');
  });

  test('正常交替历史保持不变', () {
    final input = [
      _user(1, '你好'),
      _assistant(2, '你好呀'),
      _user(3, '再见'),
    ];
    final out = ChatController.normalizeAlternatingHistory(input);
    expect(out.map((m) => m.text).toList(), ['你好', '你好呀', '再见']);
  });
}
