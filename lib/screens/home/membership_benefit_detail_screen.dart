import 'package:flutter/material.dart';

import '../../l10n/app_language.dart';
import '../../widgets/staggered_reveal.dart';

const _teal = Color(0xFF00A79D);
const _mintBg = Color(0xFFF6FCFB);
const _mintCircle = Color(0xFFDDF5F3);
const _ink = Color(0xFF0E2C2F);
const _ink2 = Color(0xFF475569);
const _ink3 = Color(0xFF94A3B8);

/// Full itemized breakdown of Kedota Care VIP monthly & exclusive benefits.
class MembershipBenefitDetailScreen extends StatefulWidget {
  const MembershipBenefitDetailScreen({super.key});

  @override
  State<MembershipBenefitDetailScreen> createState() =>
      _MembershipBenefitDetailScreenState();
}

class _MembershipBenefitDetailScreenState
    extends State<MembershipBenefitDetailScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animCtrl;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: _ink),
          onPressed: () => Navigator.of(context).pop(),
        ),
        titleSpacing: 0,
        title: Text(
          t(context, 'membershipDetailBenefitTitle'),
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          StaggeredReveal(
            controller: _animCtrl,
            index: 0,
            totalItems: 8,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    t(context, 'membershipBenefitSectionTitle'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                ),
                Text(
                  t(context, 'membershipRenewedMonthlyLabel'),
                  style: const TextStyle(fontSize: 11.5, color: _ink3),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          StaggeredReveal(
            controller: _animCtrl,
            index: 1,
            totalItems: 8,
            child: _BenefitTile(
              icon: Icons.confirmation_number_rounded,
              title: t(context, 'membershipDetailDisc15Title'),
              subtitle: t(
                context,
                'membershipDetailCountVouchers',
              ).replaceFirst('{count}', '4'),
            ),
          ),
          const SizedBox(height: 10),
          StaggeredReveal(
            controller: _animCtrl,
            index: 2,
            totalItems: 8,
            child: _BenefitTile(
              icon: Icons.local_offer_rounded,
              title: t(context, 'membershipDetailFreeShipTitle'),
              subtitle: t(
                context,
                'membershipDetailCountVouchers',
              ).replaceFirst('{count}', '4'),
            ),
          ),
          const SizedBox(height: 10),
          StaggeredReveal(
            controller: _animCtrl,
            index: 3,
            totalItems: 8,
            child: _BenefitTile(
              icon: Icons.event_available_rounded,
              title: t(context, 'membershipDetailFreeApptTitle'),
              subtitle: t(
                context,
                'membershipDetailCountFreeAppt',
              ).replaceFirst('{count}', '1'),
            ),
          ),
          const SizedBox(height: 24),
          StaggeredReveal(
            controller: _animCtrl,
            index: 4,
            totalItems: 8,
            child: Text(
              t(context, 'membershipExclusiveSectionTitle'),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
          ),
          const SizedBox(height: 12),
          StaggeredReveal(
            controller: _animCtrl,
            index: 5,
            totalItems: 8,
            child: _BenefitTile(
              icon: Icons.confirmation_number_rounded,
              title: t(context, 'membershipExclusiveDisc25Title'),
              subtitle: t(
                context,
                'membershipDetailCountVouchers',
              ).replaceFirst('{count}', '4'),
            ),
          ),
          const SizedBox(height: 10),
          StaggeredReveal(
            controller: _animCtrl,
            index: 6,
            totalItems: 8,
            child: _BenefitTile(
              icon: Icons.local_offer_rounded,
              title: t(context, 'membershipExclusiveShipTitle'),
              subtitle: t(
                context,
                'membershipExclusiveShipCount',
              ).replaceFirst('{count}', '4'),
            ),
          ),
          const SizedBox(height: 10),
          StaggeredReveal(
            controller: _animCtrl,
            index: 7,
            totalItems: 8,
            child: _BenefitTile(
              icon: Icons.event_available_rounded,
              title: t(context, 'membershipDetailFreeApptTitle'),
              subtitle: t(
                context,
                'membershipDetailCountFreeAppt',
              ).replaceFirst('{count}', '1'),
            ),
          ),
        ],
      ),
    );
  }
}

class _BenefitTile extends StatelessWidget {
  const _BenefitTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: _mintBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE3F0EF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0E2C2F),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: _mintCircle,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 19, color: _teal),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _teal,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: _ink2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
