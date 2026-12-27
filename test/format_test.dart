import 'package:flutter_test/flutter_test.dart';
import 'package:quick_answer/format.dart';

void main() {
  test('previewAnswerText strips the leading skip notice variants', () {
    expect(previewAnswerText('>已跳过：顶部状态栏\n\n**正文**'), '**正文**');
    expect(previewAnswerText('> 已跳过: 顶部\n内容'), '内容');
    expect(
      previewAnswerText('\n  > 已跳过：xxx\r\n\r\n第一行\n> 已跳过：正文中的引用'),
      '第一行\n> 已跳过：正文中的引用',
    );
    expect(previewAnswerText('普通答案\n> 已跳过：中间'), '普通答案\n> 已跳过：中间');
    expect(previewAnswerText('  普通答案  '), '普通答案');
  });

  test('previewAnswerText falls back when only the skip notice exists', () {
    expect(previewAnswerText('>已跳过：只有这段'), '>已跳过：只有这段');
    expect(previewAnswerText('> 已跳过：xxx\n\n'), '> 已跳过：xxx');
  });
}
