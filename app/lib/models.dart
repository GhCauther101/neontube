class Video {
  const Video({
    required this.id,
    required this.title,
    this.author = '',
    this.channelId = '',
    this.duration = '',
    this.views = '',
    this.published = '',
    this.thumbnail = '',
  });

  final String id, title, author, channelId, duration, views, published, thumbnail;

  factory Video.fromJson(Map<String, dynamic> j) => Video(
        id: j['id'] as String,
        title: j['title'] as String,
        author: j['author'] as String? ?? '',
        channelId: j['channel_id'] as String? ?? '',
        duration: j['duration'] as String? ?? '',
        views: j['views'] as String? ?? '',
        published: j['published'] as String? ?? '',
        thumbnail: j['thumbnail'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'channel_id': channelId,
        'duration': duration,
        'views': views,
        'published': published,
        'thumbnail': thumbnail,
      };
}

class ChannelInfo {
  const ChannelInfo({required this.id, required this.name, this.avatar = ''});

  final String id, name, avatar;

  factory ChannelInfo.fromJson(Map<String, dynamic> j) => ChannelInfo(
        id: j['id'] as String,
        name: j['name'] as String,
        avatar: j['avatar'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'avatar': avatar};
}

class VideoPage {
  const VideoPage(this.videos, this.next, this.channel);

  final List<Video> videos;
  final String? next;
  final ChannelInfo? channel;

  factory VideoPage.fromJson(Map<String, dynamic> j) => VideoPage(
        [for (final v in j['videos'] as List) Video.fromJson(v as Map<String, dynamic>)],
        j['next'] as String?,
        j['channel'] == null ? null : ChannelInfo.fromJson(j['channel'] as Map<String, dynamic>),
      );
}

/// State of a download on the server: none, queued, downloading, ready or error.
class DownloadStatus {
  const DownloadStatus(this.state, this.progress, this.size, this.error);

  final String state;
  final double progress;
  final int size;
  final String? error;

  bool get busy => state == 'queued' || state == 'downloading';

  factory DownloadStatus.fromJson(Map<String, dynamic> j) => DownloadStatus(
        j['state'] as String,
        (j['progress'] as num).toDouble(),
        (j['size'] as num).toInt(),
        j['error'] as String?,
      );
}
