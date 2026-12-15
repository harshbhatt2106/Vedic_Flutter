import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import 'locations_master_data_tab.dart';
import 'community_master_data_tab.dart';
import 'lifestyle_master_data_tab.dart';
import 'education_career_master_data_tab.dart';

class AdminMasterDataScreen extends StatefulWidget {
  const AdminMasterDataScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<AdminMasterDataScreen> createState() => _AdminMasterDataScreenState();
}

class _AdminMasterDataScreenState extends State<AdminMasterDataScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  static const _tabs = <({String label, IconData icon})>[
    (label: 'Locations', icon: Icons.location_on_outlined),
    (label: 'Community', icon: Icons.diversity_3_outlined),
    (label: 'Mother Tongues', icon: Icons.translate_rounded),
    (label: 'Education & Career', icon: Icons.school_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppPalette.background,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 17, 18, 17),
            decoration: BoxDecoration(
              color: AppPalette.darkMaroon,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppPalette.gold.withValues(alpha: .55)),
            ),
            child: Row(children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppPalette.gold.withValues(alpha: .17),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: AppPalette.gold.withValues(alpha: .55)),
                ),
                child: const Icon(Icons.account_tree_outlined, color: AppPalette.champagne, size: 22),
              ),
              const SizedBox(width: 13),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('MASTER DATA', style: TextStyle(fontFamily: 'sans-serif', color: AppPalette.champagne, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 2.1)),
                SizedBox(height: 4),
                Text('Manage reference records', style: TextStyle(color: AppPalette.surface, fontSize: 17, fontWeight: FontWeight.w700)),
                SizedBox(height: 3),
                Text('Maintain the data used across VedicVivah.', style: TextStyle(fontFamily: 'sans-serif', color: Color(0xFFE8D9D0), fontSize: 11, height: 1.35)),
              ])),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Container(
            decoration: BoxDecoration(
              color: AppPalette.surface,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: AppPalette.border),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: AppPalette.darkMaroon,
                borderRadius: BorderRadius.circular(11),
              ),
              labelColor: AppPalette.surface,
              unselectedLabelColor: AppPalette.secondary,
              labelStyle: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w700),
              unselectedLabelStyle: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w600),
              padding: const EdgeInsets.all(5),
              labelPadding: const EdgeInsets.symmetric(horizontal: 12),
              tabs: [
                for (final tab in _tabs)
                  Tab(
                    height: 43,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(tab.icon, size: 16),
                      const SizedBox(width: 7),
                      Text(tab.label),
                    ]),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: Container(
              decoration: BoxDecoration(
                color: AppPalette.surface.withValues(alpha: .68),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: AppPalette.border.withValues(alpha: .8)),
              ),
              clipBehavior: Clip.antiAlias,
              child: TabBarView(
                controller: _tabController,
                children: [
                  LocationsMasterDataTab(apiClient: widget.apiClient),
                  CommunityMasterDataTab(apiClient: widget.apiClient),
                  LifestyleMasterDataTab(apiClient: widget.apiClient),
                  EducationCareerMasterDataTab(apiClient: widget.apiClient),
                ],
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
