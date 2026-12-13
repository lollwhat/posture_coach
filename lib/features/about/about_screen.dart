import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/list_row.dart';
import '../../app/widgets/note_page.dart';
import '../coaching/camera_privacy_note.dart';
import '../history/delete_all_data.dart';
import '../onboarding/disclaimer_copy.dart';

/// The app's version, shown on About and on the licences page. Must match
/// `version:` in `pubspec.yaml` (a test checks it).
const appVersion = '1.0.0';

/// Where the user's own records are kept (v1 is local-only). Not "only on
/// this phone": the phone's own backups may include them.
const aboutStorageStatement =
    'Your history and routines are stored on this phone, and the app never '
    'sends them anywhere. You can remove them at any time with Delete all my '
    'data on the About page.';

/// The bundled font and its licence (visual design spec section 3, D56).
/// The licence text ships in `assets/fonts/`.
const fontLicenceStatement =
    'Font: Manrope (The Manrope Project Authors), under the SIL Open Font '
    'License 1.1';

/// The pose detector (the app's only ML component).
const poseDetectionCredit = 'Pose detection: Google ML Kit, on this phone';

/// About and credits (D54 white page, U3). Reached from Home's app bar.
/// Fits one screen; the safety advice (whose intro says what the app
/// does), privacy and licences open their own pages. "Delete all my data"
/// (HE-3) sits under Privacy (D62; it was on History).
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => NotePage(
    heading: 'About and credits',
    children: [
      const NoteText('Version $appVersion', key: ValueKey('about_version')),
      _LinkRow(
        key: const ValueKey('about_safety'),
        label: 'Safety advice',
        onTap: () => _open(context, const AboutSafetyScreen()),
      ),
      _LinkRow(
        key: const ValueKey('about_privacy'),
        label: 'Privacy',
        onTap: () => _open(context, const AboutPrivacyScreen()),
      ),
      const Align(
        alignment: AlignmentDirectional.centerStart,
        child: DeleteAllDataButton(),
      ),
      // A section heading, not a page title: it grows with the text under
      // it, so it is never the smaller of the two.
      const NoteSectionHeading('Credits'),
      const NoteRow(
        text: fontLicenceStatement,
        icon: Icons.text_fields,
        textKey: ValueKey('font_licence'),
      ),
      const NoteRow(text: poseDetectionCredit, icon: Icons.accessibility_new),
      _LinkRow(
        key: const ValueKey('about_licences'),
        label: 'Open-source licences',
        onTap: () => showLicensePage(
          context: context,
          applicationName: 'Formly',
          applicationVersion: appVersion,
        ),
      ),
    ],
  );

  static void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}

/// The disclaimer's safety advice, word for word (D43), so it reads the same
/// here as before first use.
class AboutSafetyScreen extends StatelessWidget {
  const AboutSafetyScreen({super.key});

  @override
  Widget build(BuildContext context) => NotePage(
    heading: 'Safety advice',
    children: [
      const NoteText(disclaimerIntro),
      for (final point in disclaimerPoints)
        NoteRow(text: point, icon: Icons.info_outline),
    ],
  );
}

/// Where camera frames and the user's records go (NF-4).
class AboutPrivacyScreen extends StatelessWidget {
  const AboutPrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) => const NotePage(
    heading: 'Privacy',
    children: [
      NoteRow(text: cameraPrivacyStatement, icon: Icons.lock_outline),
      NoteRow(text: aboutStorageStatement, icon: Icons.phone_iphone),
    ],
  );
}

/// A grey row with a chevron that opens a page, matching [NoteRow]'s shape.
class _LinkRow extends StatelessWidget {
  const _LinkRow({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.s),
      child: Semantics(
        container: true,
        button: true,
        child: Material(
          color: CoachColors.of(context).row,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(Radii.row)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: Sizes.minTapTarget + 8,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.l,
                  Spacing.s,
                  Spacing.m,
                  Spacing.s,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: theme.textTheme.bodyLarge
                            ?.withWeight(FontWeight.w600)
                            .copyWith(color: theme.colorScheme.onSurface),
                      ),
                    ),
                    // Keep short labels and the disclosure icon on a
                    // single surface with the same high-contrast ink.
                    SizedBox.square(
                      dimension: ChevronCircle.size,
                      child: Icon(
                        Icons.chevron_right,
                        size: Sizes.icon,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
