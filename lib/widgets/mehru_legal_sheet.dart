import 'package:flutter/material.dart';
import '../core/constants/app_constants.dart';
import '../core/theme/mehru_colors.dart';
import '../core/theme/mehru_typography.dart';
import 'mehru_button.dart';

enum LegalDocumentType { terms, privacy }

/// Displays readable Terms of Service or Privacy Policy in a modal sheet.
class MehruLegalSheet extends StatelessWidget {
  const MehruLegalSheet({
    super.key,
    required this.type,
  });

  final LegalDocumentType type;

  static Future<void> show(BuildContext context, LegalDocumentType type) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: MehruColors.ivory,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => MehruLegalSheet(type: type),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isTerms = type == LegalDocumentType.terms;
    final title = isTerms ? 'Terms of Service' : 'Privacy Policy';
    final body = isTerms
        ? AppConstants.termsOfServiceText
        : AppConstants.privacyPolicyText;

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: MehruColors.beigeDark,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'M E H R U / L E G A L',
                  style: MehruTypography.eyebrow(),
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  style: MehruTypography.headlineMedium(),
                ),
                const SizedBox(height: 14),
                const Divider(),
                const SizedBox(height: 14),
                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    child: Text(
                      body,
                      style: MehruTypography.bodyMedium(
                        color: MehruColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                MehruButton(
                  label: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
