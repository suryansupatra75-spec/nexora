import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/features/messages/chat_attachment.dart';

void main() {
  const a = '11111111-1111-4111-8111-111111111111';
  const b = '22222222-2222-4222-8222-222222222222';
  const file = ChatAttachment('$a/$b/$a', 'Notes.pdf', 'application/pdf', 1024);
  test('private file descriptors survive message storage', () {
    expect(ChatAttachment.parse(file.body)?.label, 'Document · Notes.pdf');
    expect(ChatAttachment.parse(file.body)?.path, file.path);
    expect(ChatAttachment.parse('hello'), isNull);
  });
  test('reject malformed paths, misleading extensions and excessive sizes', () {
    for (final bad in [
      'nxfile:[]',
      file.body.replaceFirst(a, '..'),
      file.body.replaceFirst('Notes', '../Notes'),
      file.body.replaceFirst('.pdf', '.exe'),
      file.body.replaceFirst('1024', '5242881'),
    ]) {
      expect(ChatAttachment.parse(bad), isNull);
    }
  });
}
