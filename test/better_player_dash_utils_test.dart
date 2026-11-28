import 'package:better_player_plus/src/asms/better_player_asms_utils.dart';
import 'package:better_player_plus/src/dash/better_player_dash_utils.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Torino vs Lazio PARAMOUNT+ FHD stream (Nov 28, 2026): LivXow's
/// Select Track listed exactly these five video renditions, while
/// FliXtended's Quality sheet came up empty — the manifest is DASH, and
/// [BetterPlayerAsmsUtils.parse] was sending every manifest through the
/// HLS parser, which yields no tracks at all for DASH XML.
const _torinoMpd = '''
<?xml version="1.0" encoding="UTF-8"?>
<MPD xmlns="urn:mpeg:dash:schema:mpd:2011" type="dynamic" minimumUpdatePeriod="PT2S">
  <Period>
    <AdaptationSet mimeType="video/mp4" contentType="video">
      <Representation id="v1" width="1024" height="576" bandwidth="1400000" frameRate="25" codecs="avc1.4d401f" />
      <Representation id="v2" width="704" height="396" bandwidth="350000" frameRate="25" codecs="avc1.4d401f" />
      <Representation id="v3" width="960" height="540" bandwidth="700000" frameRate="30000/1001" codecs="avc1.4d401f" />
      <Representation id="v4" width="1280" height="720" bandwidth="2100000" frameRate="25" codecs="avc1.4d401f" />
      <Representation id="v5" width="1280" height="720" bandwidth="4200000" frameRate="25" codecs="avc1.4d401f" />
    </AdaptationSet>
    <AdaptationSet mimeType="audio/mp4" contentType="audio" lang="en">
      <Representation id="a1" bandwidth="128000" codecs="mp4a.40.2" />
    </AdaptationSet>
  </Period>
</MPD>
''';

const _masterPlaylist = '''
#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=1400000,RESOLUTION=1024x576
http://example.com/576.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=4200000,RESOLUTION=1280x720
http://example.com/720.m3u8
''';

void main() {
  test('DASH manifest parses to Auto plus every video rendition', () async {
    final holder = await BetterPlayerDashUtils.parse(
      _torinoMpd,
      'https://example.com/stream.mpd',
    );
    final tracks = holder.tracks!;
    // Auto first, then the five renditions in manifest order.
    expect(tracks.length, 6);
    expect(tracks[0].width, 0);
    expect(tracks[0].height, 0);
    expect(tracks[0].bitrate, 0);
    expect(
      tracks.sublist(1).map((t) => (t.width, t.height, t.bitrate)).toList(),
      [
        (1024, 576, 1400000),
        (704, 396, 350000),
        (960, 540, 700000),
        (1280, 720, 2100000),
        (1280, 720, 4200000),
      ],
    );
    expect(holder.audios!.length, 1);
  });

  test('a fractional frameRate does not kill the whole manifest', () async {
    final holder = await BetterPlayerDashUtils.parse(
      _torinoMpd,
      'https://example.com/stream.mpd',
    );
    // The 960x540 rendition declares frameRate="30000/1001".
    expect(holder.tracks![3].frameRate, 30);
    expect(holder.tracks!.length, 6);
  });

  test('ASMS parse routes DASH manifests to the DASH parser', () async {
    final holder = await BetterPlayerAsmsUtils.parse(
      _torinoMpd,
      'https://example.com/stream.mpd?token=abc',
    );
    expect(holder.tracks!.length, 6);
    expect(holder.tracks![1].height, 576);
  });

  test('ASMS parse still routes HLS playlists to the HLS parser', () async {
    final holder = await BetterPlayerAsmsUtils.parse(
      _masterPlaylist,
      'https://example.com/master.m3u8',
    );
    final tracks = holder.tracks!;
    expect(tracks.length, 3);
    expect(tracks[0].width, 0);
    expect((tracks[1].width, tracks[1].height, tracks[1].bitrate),
        (1024, 576, 1400000));
    expect((tracks[2].width, tracks[2].height, tracks[2].bitrate),
        (1280, 720, 4200000));
  });
}
