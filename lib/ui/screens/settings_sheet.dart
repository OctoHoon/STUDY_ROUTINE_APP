import '../../l10n/tr.dart';
import 'package:flutter/material.dart';
import '../keep_words.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../data/app_controller.dart';
import '../reminder.dart';
import '../sfx.dart';
import '../widgets/currency.dart';

/// 앱 판 번호. pubspec.yaml 의 version 과 같아야 한다(시험 test/settings_test.dart 가 견준다).
const appVersion = '1.0.0';

/// 자동으로 백업되는 곳은 기기마다 다르다.
String autoBackupNote({bool web = kIsWeb, TargetPlatform? platform}) => web
    ? tr('지금은 이 브라우저에만 저장돼요. 방문 기록을 지우면 사라지니 백업 파일을 만들어 두세요.')
    : (platform ?? defaultTargetPlatform) == TargetPlatform.iOS
        ? tr('아이폰 iCloud 백업이 켜져 있으면 앱 기록도 함께 백업돼요.')
        : tr('휴대폰의 Google 백업이 켜져 있으면 앱 기록도 함께 백업돼요.');

/// 설정: 소리, 알림, 언어·생일, 기록 백업, 앱 정보.
Future<void> showSettingsSheet(BuildContext context, AppController c) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) => ListenableBuilder(
      listenable: Listenable.merge([c, Reminder.allowed, Reminder.recordingOn]),
      builder: (ctx, _) {
        final st = c.state;
        final at = TimeOfDay(hour: st.reminderMinutes ~/ 60, minute: st.reminderMinutes % 60);
        final atText = fmtClock(st.reminderMinutes ~/ 60, st.reminderMinutes % 60);
        // 작은 폰·큰 글씨에서도 넘치지 않게 스크롤된다.
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(tr('설정'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              SwitchListTile(
                key: const Key('setSound'),
                title: Text(tr('효과음')),
                value: st.soundOn,
                onChanged: (v) async {
                  await c.setSound(v);
                  SfxPlayer.enabled = v;
                  SfxPlayer.play(Sfx.tap);
                },
              ),
              SwitchListTile(
                key: const Key('setMusic'),
                title: Text(tr('배경음')),
                value: st.musicOn,
                onChanged: (v) => c.setMusic(on: v),
              ),
              SwitchListTile(
                key: const Key('setFocusMusic'),
                title: Text(tr('기록하는 동안 소리')),
                subtitle: Text(keepWords(tr('기록 화면 왼쪽 아래에서 빗소리 등으로 바꿔요'))),
                value: st.focusMusicOn,
                onChanged: st.musicOn ? (v) => c.setMusic(focus: v) : null,
              ),
              const Divider(),
              // 앱에서는 켰는데 휴대폰 설정에서 막혀 있으면 울리지 않는다. 바로 고치러 갈 수 있게.
              if (Reminder.allowed.value == false && (st.reminderOn || Reminder.recordingOn.value))
                ListTile(
                  key: const Key('noticeBlocked'),
                  leading: const Icon(Icons.notifications_off_outlined, color: Color(0xFFB4442F)),
                  title: Text(keepWords(tr('휴대폰에서 알림이 꺼져 있어요'))),
                  subtitle: Text(keepWords(tr('누르면 휴대폰 설정에서 켤 수 있어요'))),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    if (!await Reminder.requestPermission()) await Reminder.openPhoneSettings();
                  },
                ),
              SwitchListTile(
                key: const Key('setReminder'),
                title: Text(tr('저녁 마감 알림')),
                subtitle: Text(keepWords(Reminder.supported
                    ? tr('매일 {p0}에 알려 줘요. 이미 마감했거나 쉬는 날은 건너뛰어요', {'p0': atText})
                    : tr('휴대폰 앱에서 동작해요 (웹 시험판은 알림 없음)'))),
                value: st.reminderOn,
                onChanged: (v) async {
                  await c.setReminder(on: v);
                  if (v) await Reminder.requestPermission();
                },
              ),
              ListTile(
                key: const Key('setReminderTime'),
                enabled: st.reminderOn,
                leading: const Icon(Icons.schedule),
                title: Text(tr('알림 시각')),
                trailing: Text(atText, style: const TextStyle(fontWeight: FontWeight.bold)),
                onTap: () async {
                  final t = await showTimePicker(context: ctx, initialTime: at);
                  if (t == null) return;
                  await c.setReminder(minutes: t.hour * 60 + t.minute);
                },
              ),
              if (Reminder.supported)
                SwitchListTile(
                  key: const Key('setRecNotice'),
                  title: Text(tr('기록 중 알림')),
                  subtitle: Text(keepWords(tr('목표를 채웠을 때와 3시간이 넘었을 때 알려 줘요'))),
                  value: Reminder.recordingOn.value,
                  onChanged: (v) async {
                    await Reminder.setRecording(v);
                    if (v) await Reminder.requestPermission();
                  },
                ),
              const Divider(),
              ListTile(
                key: const Key('setLang'),
                leading: const Icon(Icons.language),
                // 언어를 잘못 골라도 찾을 수 있게 두 언어로 쓴다.
                title: const Text('언어 · Language'),
                trailing: DropdownButton<String?>(
                  value: c.state.lang,
                  underline: const SizedBox.shrink(),
                  items: [
                    DropdownMenuItem(value: null, child: Text(tr('기기 언어'))),
                    for (final l in AppLang.values) DropdownMenuItem(value: l.name, child: Text(l.label)),
                  ],
                  onChanged: (v) => c.setLang(v),
                ),
              ),
              ListTile(
                key: const Key('setBirthday'),
                leading: const Icon(Icons.cake_outlined),
                title: Text(tr('내 생일')),
                subtitle: Text(keepWords(c.state.birthday == null
                    ? tr('알려 주면 그날 펫이 축하해 줘요 (기기에만 저장)')
                    : DateFormat.MMMMd(appLang.name).format(DateTime(2024, int.parse(c.state.birthday!.substring(0, 2)), int.parse(c.state.birthday!.substring(3)))))),
                onTap: () => _pickBirthday(ctx, c),
              ),
              ListTile(
                key: const Key('replayTutorial'),
                leading: const Icon(Icons.help_outline),
                title: Text(tr('새싹이 안내 다시 보기')),
                onTap: () async {
                  Navigator.pop(ctx);
                  await c.setTutorialDone(false);
                },
              ),
              const Divider(),
              ListTile(
                key: const Key('exportCsv'),
                leading: const Icon(Icons.ios_share),
                title: Text(tr('기록 내보내기')),
                subtitle: Text(keepWords(tr('기록과 한 줄 일기를 표 파일(CSV)로 저장하거나 보내요'))),
                onTap: () async {
                  final csv = c.exportCsv();
                  final name = 'haru-records-${c.todayKey}.csv';
                  try {
                    await SharePlus.instance.share(ShareParams(
                      files: [XFile.fromData(utf8.encode(csv), mimeType: 'text/csv', name: name)],
                      fileNameOverrides: [name],
                      subject: tr('내 기록'),
                    ));
                  } catch (e) {
                    debugPrint(tr('내보내기 실패: {p0}', {'p0': e}));
                    if (ctx.mounted) {
                      _tellFailed(ctx, tr('내보내기를 못 했어요.'));
                    }
                  }
                },
              ),
              ListTile(
                key: const Key('backupMake'),
                leading: const Icon(Icons.save_alt),
                title: Text(tr('백업 파일 만들기')),
                subtitle: Text(keepWords(tr('펫·씨앗·기록·방을 모두 파일 하나에 담아요. 파일 앱이나 메일에 저장해 두세요.'))),
                onTap: () async {
                  final name = c.backupFileName;
                  try {
                    await SharePlus.instance.share(ShareParams(
                      files: [XFile.fromData(utf8.encode(c.exportBackup()), mimeType: 'application/json', name: name)],
                      fileNameOverrides: [name],
                      subject: tr('하루새싹 백업'),
                    ));
                  } catch (e) {
                    debugPrint(tr('백업 실패: {p0}', {'p0': e}));
                    if (ctx.mounted) {
                      _tellFailed(ctx, tr('백업 파일을 못 만들었어요.'));
                    }
                  }
                },
              ),
              ListTile(
                key: const Key('backupLoad'),
                leading: const Icon(Icons.restore),
                title: Text(tr('백업 불러오기')),
                subtitle: Text(keepWords(tr('백업 파일로 되돌려요. 지금 기록은 백업 내용으로 바뀌어요.'))),
                onTap: () {
                  Navigator.pop(ctx);
                  pickAndRestoreBackup(context, c);
                },
              ),
              ListTile(
                leading: const Icon(Icons.cloud_outlined),
                title: Text(tr('자동 백업')),
                subtitle: Text(keepWords(autoBackupNote())),
              ),
              const Divider(),
              ListTile(
                key: const Key('aboutApp'),
                leading: const Icon(Icons.info_outline),
                title: Text(tr('앱 정보')),
                subtitle: Text(tr('버전 {p0} · 오픈소스 라이선스', {'p0': appVersion})),
                onTap: () => showLicensePage(context: ctx, applicationName: tr('하루새싹'), applicationVersion: appVersion),
              ),
            ]),
          ),
        );
      },
    ),
  );
}

/// 설정 창이 화면을 덮고 있으면 아래에 뜨는 알림 띠가 창 뒤에 가려 안 보인다. 그래서 작은 창으로 알린다.
Future<void> _tellFailed(BuildContext context, String text) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(keepWords(text)),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('확인')))],
      ),
    );

/// 백업 파일을 골라 요약을 보여 주고, 확인하면 되살린다.
Future<void> pickAndRestoreBackup(BuildContext context, AppController c, {Future<String?> Function()? pick}) async {
  final messenger = ScaffoldMessenger.of(context);
  String? text;
  try {
    text = await (pick ??
        () async {
          final f = await FilePicker.pickFile(type: FileType.any);
          if (f == null) return null;
          return utf8.decode(await f.readAsBytes(), allowMalformed: true);
        })();
  } catch (e) {
    debugPrint(tr('파일 고르기 실패: {p0}', {'p0': e}));
  }
  if (text == null) return;
  final info = c.readBackup(text);
  if (info == null) {
    messenger..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(tr('하루새싹 백업 파일이 아니에요.'))));
    return;
  }
  if (!context.mounted) return;
  String d(DateTime t) => '${DateFormat.yMMMd(appLang.name).format(t)} ${fmtClock(t.hour, t.minute)}';
  final ok = await showDialog<bool>(
    context: context,
    builder: (dctx) => AlertDialog(
      title: Text(tr('이 백업으로 되돌릴까요?')),
      content: Text(keepWords([
        if (info.at != null) tr('만든 때: {p0}', {'p0': d(info.at!)}),
        if (info.pet != null) tr('펫: {p0}', {'p0': info.pet}),
        tr('도장 {p0}개 · 기록 {p1}시간 {p2}분', {'p0': info.days, 'p1': info.minutes ~/ 60, 'p2': info.minutes % 60}),
        tr('씨앗 {p0}', {'p0': commas(info.seeds)}),
        '',
        tr('지금 앱의 기록은 이 백업 내용으로 바뀌어요.'),
      ].join('\n'))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dctx, false), child: Text(tr('그만두기'))),
        FilledButton(key: const Key('backupConfirm'), onPressed: () => Navigator.pop(dctx, true), child: Text(tr('되돌리기'))),
      ],
    ),
  );
  if (ok != true) return;
  final hadPet = c.state.onboarded;
  await c.restoreBackup(info);
  messenger..hideCurrentSnackBar()..showSnackBar(SnackBar(
    content: Text(tr('백업을 불러왔어요!')),
    // 다른 파일을 잘못 고른 경우를 위해. 처음 쓰는 기기면 되돌릴 것이 없다.
    action: hadPet ? SnackBarAction(label: tr('되돌리기'), onPressed: c.undoRestore) : null,
    duration: const Duration(seconds: 8),
    persist: false,
  ));
}

Future<void> _pickBirthday(BuildContext context, AppController c) async {
  var m = c.state.birthday == null ? 1 : int.parse(c.state.birthday!.substring(0, 2));
  var d = c.state.birthday == null ? 1 : int.parse(c.state.birthday!.substring(3));
  const lastDay = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  final r = await showDialog<String>(
    context: context,
    builder: (dctx) => StatefulBuilder(
      builder: (dctx, set) => AlertDialog(
        title: Text(tr('내 생일')),
        content: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          DropdownButton<int>(
            key: const Key('birthMonth'),
            value: m,
            items: [for (var i = 1; i <= 12; i++) DropdownMenuItem(value: i, child: Text(DateFormat.MMM(appLang.name).format(DateTime(2024, i))))],
            onChanged: (v) => set(() {
              m = v!;
              if (d > lastDay[m - 1]) d = lastDay[m - 1];
            }),
          ),
          const SizedBox(width: 12),
          DropdownButton<int>(
            key: const Key('birthDay'),
            value: d,
            items: [for (var i = 1; i <= lastDay[m - 1]; i++) DropdownMenuItem(value: i, child: Text(DateFormat.d(appLang.name).format(DateTime(2024, 1, i))))],
            onChanged: (v) => set(() => d = v!),
          ),
        ]),
        actions: [
          if (c.state.birthday != null) TextButton(onPressed: () => Navigator.pop(dctx, ''), child: Text(tr('지우기'))),
          TextButton(onPressed: () => Navigator.pop(dctx), child: Text(tr('취소'))),
          FilledButton(
            key: const Key('birthSave'),
            onPressed: () => Navigator.pop(dctx, '${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}'),
            child: Text(tr('저장')),
          ),
        ],
      ),
    ),
  );
  if (r == null) return;
  await c.setBirthday(r.isEmpty ? null : r);
}
