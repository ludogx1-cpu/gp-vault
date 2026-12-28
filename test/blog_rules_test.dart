import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gp_faucet/src/blog_rules.dart';

void main() {
  test('removes leaked headers at the top or after a title', () {
    expect(cleanBlogContent('Subject: Come back\r\n\r\nHey'), 'Hey');
    expect(cleanBlogContent('Title\nMeta Description: "x"\nBody'), 'Title\nBody');
  });

  test('leaves the same words alone further down', () {
    const text = '1\n2\n3\n4\n5\nSubject: kept';
    expect(cleanBlogContent(text), text);
  });

  test('shows the current contact address in older posts', () {
    expect(cleanBlogContent('Mail ludogx1@gmail.com'), 'Mail support@goldenpaw.dog');
  });

  test('every post retired from the website is retired in the app', () {
    final source = File('tools/blog/post_rules.mjs').readAsStringSync();
    final ids = RegExp(r"^  '([^']+)',", multiLine: true).allMatches(source).map((m) => m.group(1)!).toSet();
    expect(ids, hasLength(7));
    expect(retiredPostIds, containsAll(ids));
  });
}
