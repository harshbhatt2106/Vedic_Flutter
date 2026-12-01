import 'package:flutter/material.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/api/api_client.dart';
import 'locations_master_data_tab.dart';
import 'community_master_data_tab.dart';
import 'lifestyle_master_data_tab.dart';
import 'education_career_master_data_tab.dart';

/// Mirrors the Master Data destination's four MAUI pages: AdminLocationsPage,
/// AdminCommunityPage, AdminHobbiesHabitsPage (Mother Tongue/Hobby/Habit) and
/// AdminEducationCareerPage. Each sub-tab is its own self-contained widget
/// with its own loading/error state, matching its MAUI page 1:1.
class AdminMasterDataScreen extends StatefulWidget {
  const AdminMasterDataScreen({super.key, required this.apiClient});
  final ApiClient apiClient;

  @override
  State<AdminMasterDataScreen> createState() => _AdminMasterDataScreenState();
}

class _AdminMasterDataScreenState extends State<AdminMasterDataScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('REFERENCE DATA', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, letterSpacing: 1.8, color: AppPalette.gold, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text('Master data', style: Theme.of(context).textTheme.headlineMedium),
        ]),
      ),
      TabBar(
        controller: _tabController,
        isScrollable: true,
        labelColor: AppPalette.darkMaroon,
        indicatorColor: AppPalette.gold,
        tabs: const [
          Tab(text: 'Locations'),
          Tab(text: 'Community'),
          Tab(text: 'Mother Tongues'),
          Tab(text: 'Education & Career'),
        ],
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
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
    ]);
  }
}
