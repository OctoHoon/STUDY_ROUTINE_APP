import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:convert';

import '../../data/app_controller.dart';
import '../reminder.dart';
import '../sfx.dart';

/// 설정: 효과음, 저녁 마감 알림, 기록 내보내기, 백업 안내.
Future<void> showSettingsSheet(BuildContext context, AppController c) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => ListenableBuilder(
      listenable: c,
      builder: (ctx, _) {
        final st = c.state;
        final at = TimeOfDay(hour: st.reminderMinutes ~/ 60, minute: st.reminderMinutes % 60);
        final atText = '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
        Future<void> reapply() => Reminder.apply(
            on: c.state.reminderOn, minutes: c.state.reminderMinutes, petName: c.state.petName ?? '펫');
        // 작은 폰·큰 글씨에서도 넘치지 않게 스크롤된다.
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('설정', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              SwitchListTile(
                key: const Key('setSound'),
                title: const Text('효과음'),
                value: st.soundOn,
                onChanged: (v) async {
                  await c.setSound(v);
                  SfxPlayer.enabled = v;
                  SfxPlayer.play(Sfx.tap);
                },
              ),
              SwitchListTile(
                key: const Key('setMusic'),
                title: const Text('배경음'),
                subtitle: const Text('집에서 나오는 곡(밤엔 느린 피아노). 다른 앱 음악과 같이 나와요'),
                value: st.musicOn,
                onChanged: (v) => c.setMusic(on: v),
              ),
              SwitchListTile(
                key: const Key('setFocusMusic'),
                title: const Text('기록하는 동안 활동 음악'),
                subtitle: const Text('공부는 잔잔한 피아노, 운동은 신나는 곡, 취미·생활도 각자 곡'),
                value: st.focusMusicOn,
                onChanged: st.musicOn ? (v) => c.setMusic(focus: v) : null,
              ),
              SwitchListTile(
                key: const Key('setReminder'),
                title: const Text('저녁 마감 알림'),
                subtitle: Text(Reminder.supported
                    ? '매일 $atText에 한 번 알려 줘요'
                    : '휴대폰 앱에서 동작해요 (웹 시험판은 알림 없음)'),
                value: st.reminderOn,
                onChanged: (v) async {
                  await c.setReminder(on: v);
                  await reapply();
                },
              ),
              ListTile(
                key: const Key('setReminderTime'),
                enabled: st.reminderOn,
                leading: const Icon(Icons.schedule),
                title: const Text('알림 시각'),
                trailing: Text(atText, style: const TextStyle(fontWeight: FontWeight.bold)),
                onTap: () async {
                  final t = await showTimePicker(context: ctx, initialTime: at);
                  if (t == null) return;
                  await c.setReminder(minutes: t.hour * 60 + t.minute);
                  await reapply();
                },
              ),
              const Divider(),
              ListTile(
                key: const Key('replayTutorial'),
                leading: const Icon(Icons.help_outline),
                title: const Text('새싹이 안내 다시 보기'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await c.setTutorialDone(false);
                },
              ),
              ListTile(
                key: const Key('exportCsv'),
                leading: const Icon(Icons.ios_share),
                title: const Text('기록 내보내기'),
                subtitle: const Text('기록과 한 줄 일기를 표 파일(CSV)로 저장하거나 보내요'),
                onTap: () async {
                  final csv = c.exportCsv();
                  final name = 'haru-records-${c.todayKey}.csv';
                  try {
                    await SharePlus.instance.share(ShareParams(
                      files: [XFile.fromData(utf8.encode(csv), mimeType: 'text/csv', name: name)],
                      fileNameOverrides: [name],
                      subject: '내 기록',
                    ));
                  } catch (e) {
                    debugPrint('내보내기 실패: $e');
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('내보내기를 못 했어요.')));
                    }
                  }
                },
              ),
              const ListTile(
                leading: Icon(Icons.cloud_outlined),
                title: Text('백업'),
                subtitle: Text('기록은 이 휴대폰에 저장되고, 아이폰 iCloud 백업이 켜져 있으면 함께 백업돼요.'),
              ),
            ]),
          ),
        );
      },
    ),
  );
}
