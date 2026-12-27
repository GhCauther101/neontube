import 'package:flutter_test/flutter_test.dart';
import 'package:neontube/models.dart';

void main() {
  test('Video survives a JSON round trip', () {
    const video = Video(id: 'abcdefghijk', title: 'Neon', channelId: 'UC1', duration: '3:21');
    final copy = Video.fromJson(video.toJson());
    expect(copy.toJson(), video.toJson());
  });
}
