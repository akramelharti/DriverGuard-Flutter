import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ionicons/ionicons.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../i18n/i18n.dart';
import '../models/app_settings.dart';
import '../models/enums.dart';
import '../services/account_service.dart';
import '../store/auth_store.dart';
import '../store/session_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/app_text_field.dart';
import '../widgets/large_title_scroll.dart';
import '../widgets/list_row.dart';
import '../widgets/logo.dart';
import '../widgets/panel.dart';
import '../widgets/pill_button.dart';
import '../widgets/segmented_control.dart';
import '../widgets/theme_preview.dart';

const int _contactSlots = 3;

/// Settings: appearance, detection, alerts, reminders, emergency contacts /
/// SOS number and the account section, as grouped One UI cards.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final SessionStore _store;
  late final List<TextEditingController> _contacts;
  late final List<FocusNode> _contactFocus;
  late final TextEditingController _sos;
  late final FocusNode _sosFocus;

  // What the drafts last agreed with (initial value or last committed value),
  // so an *external* change (cloud pull after login) can be told apart from
  // the user's own edits.
  List<String> _knownContacts = const [];
  String _knownSos = '';

  @override
  void initState() {
    super.initState();
    _store = context.read<SessionStore>();
    final s = _store.settings;
    _knownContacts = List.of(s.emergencyContacts);
    _knownSos = s.sosNumber;

    _contacts = List.generate(
      _contactSlots,
      (i) => TextEditingController(
        text: i < s.emergencyContacts.length ? s.emergencyContacts[i] : '',
      ),
    );
    // Commit a draft when its field loses focus (the RN `onBlur`).
    _contactFocus = List.generate(_contactSlots, (_) {
      final node = FocusNode();
      node.addListener(() {
        if (!node.hasFocus) {
          _commitContacts();
        }
      });
      return node;
    });
    _sos = TextEditingController(text: s.sosNumber);
    _sosFocus = FocusNode()
      ..addListener(() {
        if (!_sosFocus.hasFocus) {
          _commitSos();
        }
      });
    _store.addListener(_onStoreChanged);
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    for (final c in _contacts) {
      c.dispose();
    }
    for (final f in _contactFocus) {
      f.dispose();
    }
    _sos.dispose();
    _sosFocus.dispose();
    super.dispose();
  }

  void _onStoreChanged() {
    final s = _store.settings;
    if (!listEquals(s.emergencyContacts, _knownContacts) &&
        !_contactFocus.any((f) => f.hasFocus)) {
      _knownContacts = List.of(s.emergencyContacts);
      for (var i = 0; i < _contactSlots; i++) {
        _contacts[i].text = i < s.emergencyContacts.length
            ? s.emergencyContacts[i]
            : '';
      }
    }
    if (s.sosNumber != _knownSos && !_sosFocus.hasFocus) {
      _knownSos = s.sosNumber;
      _sos.text = s.sosNumber;
    }
  }

  void _commitContacts() {
    final next = _contacts
        .map((c) => c.text.trim())
        .where((c) => c.isNotEmpty)
        .toList();
    if (listEquals(next, _store.settings.emergencyContacts)) {
      return;
    }
    _knownContacts = List.of(next);
    _store.updateSettings((s) => s.copyWith(emergencyContacts: next));
  }

  void _commitSos() {
    final next = _sos.text.trim();
    if (next == _store.settings.sosNumber) {
      return;
    }
    _knownSos = next;
    _store.updateSettings((s) => s.copyWith(sosNumber: next));
  }

  Future<void> _confirmDelete() async {
    final account = context.read<AccountService>();
    final confirmed = await showConfirmDialog(
      context,
      title: context.tr('settings.deleteTitle'),
      message: context.tr('settings.deleteBody'),
      confirmLabel: context.tr('common.delete'),
      cancelLabel: context.tr('common.cancel'),
      destructive: true,
    );
    if (confirmed) {
      await account.deleteAccount();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final settings = context.select<SessionStore, AppSettings>(
      (s) => s.settings,
    );
    final phone = context.select<AuthStore, String?>(
      (a) => a.session?.user.phone,
    );
    final update = _store.updateSettings;
    const gap = SizedBox(height: Spacing.xl);

    return LargeTitleScrollView(
      eyebrow: context.t('settings.eyebrow'),
      title: context.t('settings.title'),
      keyboardDismissOnDrag: true,
      children: [
        // ---- Appearance ----
        Panel(
          title: context.t('settings.appearance'),
          padding: const EdgeInsets.fromLTRB(Spacing.lg, 20, Spacing.lg, Spacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final (mode, key) in const [
                    (ThemePreference.light, 'settings.theme.light'),
                    (ThemePreference.dark, 'settings.theme.dark'),
                    (ThemePreference.system, 'settings.theme.system'),
                  ])
                    ThemePreviewTile(
                      mode: mode,
                      label: context.t(key),
                      selected: settings.theme == mode,
                      onTap: () => update((s) => s.copyWith(theme: mode)),
                    ),
                ],
              ),
              const SizedBox(height: Spacing.md),
              _Hint(context.t('settings.themeHint'), center: true),
              const _Divider(),
              _OptionTitle(context.t('settings.language')),
              const SizedBox(height: Spacing.md),
              SegmentedControl<AppLanguage>(
                value: settings.language,
                options: const [
                  SegmentOption(AppLanguage.en, 'English'),
                  SegmentOption(AppLanguage.fr, 'Français'),
                ],
                onChanged: (v) => update((s) => s.copyWith(language: v)),
              ),
              _Hint(context.t('settings.languageHint')),
            ],
          ),
        ),

        // ---- Detection ----
        gap,
        Panel(
          title: context.t('settings.sensitivity'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedControl<Sensitivity>(
                value: settings.sensitivity,
                options: [
                  SegmentOption(Sensitivity.low, context.t('opt.low')),
                  SegmentOption(Sensitivity.medium, context.t('opt.medium')),
                  SegmentOption(Sensitivity.high, context.t('opt.high')),
                ],
                onChanged: (v) => update((s) => s.copyWith(sensitivity: v)),
              ),
              _Hint(context.t('settings.sensitivityHint')),
            ],
          ),
        ),

        // ---- Alert sound ----
        gap,
        Panel(
          title: context.t('settings.sound'),
          child: SegmentedControl<AlertSound>(
            value: settings.alertSound,
            options: [
              SegmentOption(AlertSound.beep, context.t('opt.beep')),
              SegmentOption(AlertSound.siren, context.t('opt.siren')),
              SegmentOption(AlertSound.chime, context.t('opt.chime')),
            ],
            onChanged: (v) => update((s) => s.copyWith(alertSound: v)),
          ),
        ),

        // ---- Behavior ----
        gap,
        Panel(
          title: context.t('settings.behavior'),
          padding: const EdgeInsets.symmetric(horizontal: Spacing.lg, vertical: 2),
          child: RowGroup(
            indent: 50,
            children: [
              ListRow(
                icon: Ionicons.batteryCharging,
                iconColor: c.safe,
                title: context.t('settings.autoStart'),
                subtitle: context.t('settings.autoStartHint'),
                trailing: Switch(
                  value: settings.autoStartOnCharging,
                  onChanged: (v) =>
                      update((s) => s.copyWith(autoStartOnCharging: v)),
                ),
              ),
              ListRow(
                icon: Ionicons.volumeMute,
                iconColor: c.warning,
                title: context.t('settings.mute'),
                subtitle: context.t('settings.muteHint'),
                trailing: Switch(
                  value: settings.mute,
                  onChanged: (v) => update((s) => s.copyWith(mute: v)),
                ),
              ),
            ],
          ),
        ),

        // ---- Reminders ----
        gap,
        Panel(
          title: context.t('settings.reminders'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedControl<int>(
                value: settings.reminderMinutes,
                options: [
                  SegmentOption(0, context.t('opt.off')),
                  const SegmentOption(5, '5m'),
                  const SegmentOption(30, '30m'),
                  const SegmentOption(60, '1h'),
                  const SegmentOption(120, '2h'),
                ],
                onChanged: (v) => update((s) => s.copyWith(reminderMinutes: v)),
              ),
              _Hint(context.t('settings.remindersHint')),
            ],
          ),
        ),

        // ---- Emergency contacts ----
        gap,
        Panel(
          title: context.t('settings.contacts'),
          accent: c.danger,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Hint(context.t('settings.contactsHint'), topGap: 0),
              for (var i = 0; i < _contactSlots; i++) ...[
                SizedBox(height: i == 0 ? Spacing.lg : Spacing.sm + 2),
                AppTextField(
                  controller: _contacts[i],
                  focusNode: _contactFocus[i],
                  icon: Ionicons.personOutline,
                  hint:
                      '${context.t('settings.contactPlaceholder')} ${i + 1} — +212 600 000000',
                  keyboardType: TextInputType.phone,
                ),
              ],
            ],
          ),
        ),

        // ---- SOS ----
        gap,
        Panel(
          title: context.t('settings.sos'),
          accent: c.danger,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Hint(context.t('settings.sosHint'), topGap: 0),
              const SizedBox(height: Spacing.lg),
              AppTextField(
                controller: _sos,
                focusNode: _sosFocus,
                icon: Ionicons.call,
                hint: AppSettings.defaultSosNumber,
                keyboardType: TextInputType.phone,
              ),
            ],
          ),
        ),

        // ---- Account (not shown in the SKIP_AUTH developer mode) ----
        if (!context.read<AuthStore>().guestMode) ...[
          gap,
          Panel(
            title: context.t('settings.account'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Ionicons.person, size: 22, color: c.accent),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        phone == null || phone.isEmpty
                            ? '—'
                            : (phone.startsWith('+') ? phone : '+$phone'),
                        style: AppText.h3.copyWith(color: c.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Spacing.md),
                _Hint(
                  context.t('settings.signedInAs', {'phone': phone ?? '—'}),
                  topGap: 0,
                ),
                const SizedBox(height: Spacing.lg),
                PillButton(
                  icon: Ionicons.logOutOutline,
                  label: context.t('settings.logout'),
                  variant: PillVariant.secondary,
                  height: 50,
                  onPressed: () => context.read<AccountService>().signOut(),
                ),
                const SizedBox(height: Spacing.sm + 2),
                PillButton(
                  icon: Ionicons.trashOutline,
                  label: context.t('settings.deleteAccount'),
                  variant: PillVariant.tonalDanger,
                  height: 50,
                  onPressed: _confirmDelete,
                ),
              ],
            ),
          ),
        ],

        // ---- Footer ----
        const SizedBox(height: Spacing.xxl),
        const Center(child: Logo(size: 44)),
        const SizedBox(height: Spacing.md),
        Text(
          '${AppConfig.appName} · v${AppConfig.version}',
          textAlign: TextAlign.center,
          style: AppText.label.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: Spacing.xxs),
        Text(
          context.t('settings.footerTagline'),
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(color: c.textMuted),
        ),
      ],
    );
  }
}

class _OptionTitle extends StatelessWidget {
  const _OptionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: AppText.bodyMedium.copyWith(color: context.colors.textPrimary),
      );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text, {this.topGap = Spacing.sm + 2, this.center = false});
  final String text;
  final double topGap;
  final bool center;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: topGap),
        child: Text(
          text,
          textAlign: center ? TextAlign.center : TextAlign.start,
          style: AppText.caption.copyWith(color: context.colors.textSecondary),
        ),
      );
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Container(
        height: 0.7,
        margin: const EdgeInsets.symmetric(vertical: 18),
        color: context.colors.separator,
      );
}
