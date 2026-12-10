import 'package:flutter/material.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/api/api_client.dart';
import '../../data/repositories/auth_repository.dart';
import 'login_screen.dart';
import 'registration_screen.dart';

class LandingScreen extends StatelessWidget {
  const LandingScreen({
    super.key,
    required this.repository,
    required this.apiClient,
  });

  final AuthRepository repository;
  final ApiClient apiClient;

  void _openLogin(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LoginScreen(repository: repository, apiClient: apiClient),
      ),
    );
  }

  void _openRegistration(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RegistrationScreen(repository: repository, apiClient: apiClient),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.background,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _LandingHeader(onSignIn: () => _openLogin(context))),
            SliverToBoxAdapter(
              child: _HeroSection(
                onBegin: () => _openRegistration(context),
                onSignIn: () => _openLogin(context),
              ),
            ),
            const SliverToBoxAdapter(child: _TrustStrip()),
            const SliverToBoxAdapter(child: _SectionDivider()),
            const SliverToBoxAdapter(child: _HowItWorksSection()),
            const SliverToBoxAdapter(child: _FeaturesSection()),
            const SliverToBoxAdapter(child: _PrivacySection()),
            SliverToBoxAdapter(child: _ClosingSection(onBegin: () => _openRegistration(context))),
            SliverToBoxAdapter(child: _LandingFooter(onSignIn: () => _openLogin(context))),
          ],
        ),
      ),
    );
  }
}

class _LandingHeader extends StatelessWidget {
  const _LandingHeader({required this.onSignIn});
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(21, 13, 17, 9),
    child: Row(children: [
      Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppPalette.gold.withValues(alpha: .75), width: 1.1),
          color: AppPalette.surface,
        ),
        child: const Icon(Icons.spa_outlined, color: AppPalette.maroon, size: 22),
      ),
      const SizedBox(width: 10),
      const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('VEDICVIVAH', style: TextStyle(fontSize: 15, letterSpacing: 2.2, fontWeight: FontWeight.w800, color: AppPalette.darkMaroon)),
        SizedBox(height: 2),
        Text('A MORE MEANINGFUL BEGINNING', style: TextStyle(fontFamily: 'sans-serif', fontSize: 7.5, letterSpacing: 1.15, color: AppPalette.secondary, fontWeight: FontWeight.w600)),
      ])),
      TextButton(
        onPressed: onSignIn,
        style: TextButton.styleFrom(
          foregroundColor: AppPalette.maroon,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30), side: const BorderSide(color: AppPalette.border)),
        ),
        child: const Text('Sign in', style: TextStyle(fontFamily: 'sans-serif', fontSize: 11, fontWeight: FontWeight.w700)),
      ),
    ]),
  );
}

class _HeroSection extends StatelessWidget {
  const _HeroSection({required this.onBegin, required this.onSignIn});
  final VoidCallback onBegin, onSignIn;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final compact = constraints.maxWidth < 370;
    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 20 : 24, 18, compact ? 20 : 24, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const _HeroArtwork(),
        const SizedBox(height: 27),
        Row(children: [
          Container(width: 25, height: 1, color: AppPalette.gold),
          const SizedBox(width: 9),
          const Text('ROOTED IN VALUES. MADE FOR TOMORROW.', style: TextStyle(fontFamily: 'sans-serif', fontSize: 8, letterSpacing: 1.25, color: AppPalette.gold, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 15),
        Text(
          'Where two\\njourneys become\\none.',
          style: TextStyle(
            fontSize: compact ? 39 : 44,
            height: 1.03,
            fontWeight: FontWeight.w500,
            letterSpacing: -1.15,
            color: AppPalette.darkMaroon,
          ),
        ),
        const SizedBox(height: 15),
        const Text(
          'A thoughtful space to discover a life partner, with your values, preferences and family at the heart of every step.',
          style: TextStyle(fontFamily: 'sans-serif', fontSize: 13, height: 1.7, color: AppPalette.secondary),
        ),
        const SizedBox(height: 23),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: onBegin,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(55),
              backgroundColor: AppPalette.maroon,
              foregroundColor: AppPalette.surface,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
            ),
            child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('BEGIN YOUR JOURNEY', style: TextStyle(fontFamily: 'sans-serif', fontSize: 11, letterSpacing: 1.15, fontWeight: FontWeight.w800)),
              SizedBox(width: 11),
              Icon(Icons.arrow_forward_rounded, size: 17),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Center(child: TextButton(
          onPressed: onSignIn,
          child: const Text('Already a member? Sign in', style: TextStyle(fontFamily: 'sans-serif', fontSize: 11, color: AppPalette.maroon, fontWeight: FontWeight.w700)),
        )),
        const SizedBox(height: 5),
        const Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.lock_outline_rounded, size: 12, color: AppPalette.secondary),
          SizedBox(width: 6),
          Text('A considered, privacy-conscious experience', style: TextStyle(fontFamily: 'sans-serif', fontSize: 9, color: AppPalette.secondary)),
        ])),
      ]),
    );
  });
}

class _HeroArtwork extends StatelessWidget {
  const _HeroArtwork();

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1.22,
    child: Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFECE0D0),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppPalette.gold.withValues(alpha: .28)),
      ),
      child: Stack(children: [
        Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [const Color(0xFFF5EBDD), const Color(0xFFE8D5BD), const Color(0xFFDCC2A6).withValues(alpha: .85)],
          ),
        ))),
        Positioned(right: -48, top: -70, child: Container(
          width: 245, height: 245,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppPalette.surface.withValues(alpha: .35), width: 1.2)),
        )),
        Positioned(left: -65, bottom: -100, child: Container(
          width: 260, height: 260,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppPalette.gold.withValues(alpha: .24), width: 1.1)),
        )),
        Center(child: SizedBox(
          width: 205, height: 205,
          child: Stack(alignment: Alignment.center, children: [
            Container(
              width: 190, height: 190,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppPalette.gold.withValues(alpha: .65), width: 1.1)),
            ),
            Container(
              width: 166, height: 166,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppPalette.surface.withValues(alpha: .75), width: 1)),
            ),
            Container(
              width: 139, height: 139,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFF7F0E6)),
              child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.spa_rounded, size: 47, color: AppPalette.maroon),
                SizedBox(height: 5),
                Text('॥ शुभ ॥', style: TextStyle(fontSize: 16, color: AppPalette.gold, fontWeight: FontWeight.w600)),
              ]),
            ),
            const Positioned(top: 4, child: Icon(Icons.auto_awesome, size: 17, color: AppPalette.maroon)),
            const Positioned(bottom: 4, child: Icon(Icons.auto_awesome, size: 14, color: AppPalette.gold)),
          ]),
        )),
        Positioned(left: 16, top: 17, child: _ArtworkLabel(icon: Icons.favorite_border_rounded, text: 'MEANINGFUL CONNECTIONS')),
        Positioned(right: 14, bottom: 16, child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(color: AppPalette.surface.withValues(alpha: .88), borderRadius: BorderRadius.circular(11), border: Border.all(color: AppPalette.surface)),
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.workspace_premium_outlined, size: 15, color: AppPalette.maroon),
            SizedBox(width: 7),
            Text('TRADITION · TRUST · TOGETHERNESS', style: TextStyle(fontFamily: 'sans-serif', fontSize: 7, letterSpacing: .7, color: AppPalette.darkMaroon, fontWeight: FontWeight.w800)),
          ]),
        )),
      ]),
    ),
  );
}

class _ArtworkLabel extends StatelessWidget {
  const _ArtworkLabel({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(color: AppPalette.surface.withValues(alpha: .82), borderRadius: BorderRadius.circular(30), border: Border.all(color: AppPalette.surface)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 12, color: AppPalette.maroon),
      const SizedBox(width: 6),
      Text(text, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 7, letterSpacing: .7, color: AppPalette.darkMaroon, fontWeight: FontWeight.w800)),
    ]),
  );
}

class _TrustStrip extends StatelessWidget {
  const _TrustStrip();
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(20, 0, 20, 25),
    padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 12),
    decoration: BoxDecoration(color: AppPalette.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppPalette.border)),
    child: const Row(children: [
      Expanded(child: _TrustItem(icon: Icons.fact_check_outlined, title: 'Profile review', subtitle: 'Moderation flow')),
      _VerticalRule(),
      Expanded(child: _TrustItem(icon: Icons.lock_outline_rounded, title: 'Privacy tools', subtitle: 'Account controls')),
      _VerticalRule(),
      Expanded(child: _TrustItem(icon: Icons.family_restroom_rounded, title: 'Your choices', subtitle: 'Your preferences')),
    ]),
  );
}

class _TrustItem extends StatelessWidget {
  const _TrustItem({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Column(children: [
    Icon(icon, size: 19, color: AppPalette.maroon),
    const SizedBox(height: 7),
    Text(title, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 9, color: AppPalette.ink, fontWeight: FontWeight.w800)),
    const SizedBox(height: 3),
    Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 8, color: AppPalette.secondary)),
  ]);
}

class _VerticalRule extends StatelessWidget {
  const _VerticalRule();
  @override
  Widget build(BuildContext context) => Container(width: 1, height: 42, color: AppPalette.border);
}

class _SectionDivider extends StatelessWidget {
  const _SectionDivider();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Row(children: [
      const Expanded(child: Divider(color: AppPalette.border)),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Icon(Icons.diamond_outlined, size: 13, color: AppPalette.gold.withValues(alpha: .9))),
      const Expanded(child: Divider(color: AppPalette.border)),
    ]),
  );
}

class _HowItWorksSection extends StatelessWidget {
  const _HowItWorksSection();
  @override
  Widget build(BuildContext context) => const _LandingSection(
    eyebrow: 'A THOUGHTFUL JOURNEY',
    title: 'A few steps towards\\nsomething meaningful.',
    description: 'A clear, considered experience that keeps your preferences and comfort in focus.',
    child: Column(children: [
      _JourneyStep(number: '01', icon: Icons.person_add_alt_1_rounded, title: 'Create your profile', detail: 'Share the details that help express who you are and what matters to you.'),
      _JourneyStep(number: '02', icon: Icons.manage_search_rounded, title: 'Explore compatible profiles', detail: 'Discover profiles and use partner preferences to guide your search.'),
      _JourneyStep(number: '03', icon: Icons.favorite_border_rounded, title: 'Express your interest', detail: 'Manage interests and continue conversations through the available connection tools.'),
    ]),
  );
}

class _JourneyStep extends StatelessWidget {
  const _JourneyStep({required this.number, required this.icon, required this.title, required this.detail});
  final String number, title, detail;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 17),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 34, child: Column(children: [
        Text(number, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.gold, fontWeight: FontWeight.w800, letterSpacing: 1)),
        const SizedBox(height: 9),
        Container(width: 1, height: 44, color: AppPalette.border),
      ])),
      Container(width: 43, height: 43, decoration: BoxDecoration(color: AppPalette.champagne.withValues(alpha: .45), borderRadius: BorderRadius.circular(13)), child: Icon(icon, size: 20, color: AppPalette.maroon)),
      const SizedBox(width: 13),
      Expanded(child: Padding(padding: const EdgeInsets.only(top: 1), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppPalette.ink)),
        const SizedBox(height: 5),
        Text(detail, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11, height: 1.55, color: AppPalette.secondary)),
      ]))),
    ]),
  );
}

class _FeaturesSection extends StatelessWidget {
  const _FeaturesSection();
  @override
  Widget build(BuildContext context) => Container(
    color: AppPalette.surface,
    padding: const EdgeInsets.fromLTRB(22, 31, 22, 32),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const _SectionIntro(
        eyebrow: 'DESIGNED AROUND YOU',
        title: 'More than a search.',
        description: 'Useful tools for each part of your matrimonial journey, brought together in one personal space.',
      ),
      const SizedBox(height: 20),
      LayoutBuilder(builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth < 350 ? 1 : 2;
        return GridView.count(
          crossAxisCount: crossAxisCount,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 11,
          mainAxisSpacing: 11,
          childAspectRatio: crossAxisCount == 1 ? 3.3 : 1.15,
          children: const [
            _FeatureCard(icon: Icons.search_rounded, title: 'Find matches', detail: 'Explore profiles with search and filters.'),
            _FeatureCard(icon: Icons.tune_rounded, title: 'Partner preferences', detail: 'Keep your expectations and preferences organised.'),
            _FeatureCard(icon: Icons.favorite_outline_rounded, title: 'Interest management', detail: 'View and manage the interests you send and receive.'),
            _FeatureCard(icon: Icons.photo_library_outlined, title: 'Profile & photos', detail: 'Manage your biodata and profile photos.'),
            _FeatureCard(icon: Icons.chat_bubble_outline_rounded, title: 'Conversations', detail: 'Continue chats through the in-app messaging area.'),
            _FeatureCard(icon: Icons.support_agent_outlined, title: 'Mentor support', detail: 'Access the mentor section available in the app.'),
          ],
        );
      }),
    ]),
  );
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.icon, required this.title, required this.detail});
  final IconData icon;
  final String title, detail;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppPalette.background,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: AppPalette.border.withValues(alpha: .85)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      Container(width: 32, height: 32, decoration: BoxDecoration(color: AppPalette.champagne.withValues(alpha: .55), borderRadius: BorderRadius.circular(10)), child: Icon(icon, size: 17, color: AppPalette.maroon)),
      const SizedBox(height: 9),
      Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppPalette.ink)),
      const SizedBox(height: 4),
      Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 9.5, height: 1.4, color: AppPalette.secondary)),
    ]),
  );
}

class _PrivacySection extends StatelessWidget {
  const _PrivacySection();
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 32, 22, 31),
    child: Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: const Color(0xFFF0E6D8),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: AppPalette.gold.withValues(alpha: .25)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 42, height: 42, decoration: BoxDecoration(color: AppPalette.surface.withValues(alpha: .8), borderRadius: BorderRadius.circular(13)), child: const Icon(Icons.shield_outlined, color: AppPalette.maroon, size: 22)),
        const SizedBox(width: 13),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Your profile. Your choices.', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppPalette.darkMaroon)),
          SizedBox(height: 6),
          Text('Manage account privacy, profile information and personal preferences through dedicated controls in your VedicVivah account.', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10.5, height: 1.6, color: AppPalette.secondary)),
        ])),
      ]),
    ),
  );
}

class _LandingSection extends StatelessWidget {
  const _LandingSection({required this.eyebrow, required this.title, required this.description, required this.child});
  final String eyebrow, title, description;
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 31, 22, 23),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _SectionIntro(eyebrow: eyebrow, title: title, description: description),
      const SizedBox(height: 23),
      child,
    ]),
  );
}

class _SectionIntro extends StatelessWidget {
  const _SectionIntro({required this.eyebrow, required this.title, required this.description});
  final String eyebrow, title, description;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(eyebrow, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 9, letterSpacing: 1.5, color: AppPalette.gold, fontWeight: FontWeight.w800)),
    const SizedBox(height: 9),
    Text(title, style: const TextStyle(fontSize: 29, height: 1.12, letterSpacing: -.45, fontWeight: FontWeight.w600, color: AppPalette.darkMaroon)),
    const SizedBox(height: 9),
    Text(description, style: const TextStyle(fontFamily: 'sans-serif', fontSize: 11.5, height: 1.6, color: AppPalette.secondary)),
  ]);
}

class _ClosingSection extends StatelessWidget {
  const _ClosingSection({required this.onBegin});
  final VoidCallback onBegin;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(20, 4, 20, 25),
    padding: const EdgeInsets.fromLTRB(21, 25, 21, 24),
    decoration: BoxDecoration(
      color: AppPalette.darkMaroon,
      borderRadius: BorderRadius.circular(21),
    ),
    child: Column(children: [
      const Icon(Icons.spa_outlined, size: 27, color: AppPalette.champagne),
      const SizedBox(height: 12),
      const Text('The next chapter begins\\nwith a meaningful choice.', textAlign: TextAlign.center, style: TextStyle(fontSize: 25, height: 1.15, color: AppPalette.surface, fontWeight: FontWeight.w500)),
      const SizedBox(height: 10),
      Text('Take the first step towards a connection shaped by what matters to you.', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'sans-serif', fontSize: 10.5, height: 1.55, color: AppPalette.surface.withValues(alpha: .75))),
      const SizedBox(height: 19),
      SizedBox(width: double.infinity, child: OutlinedButton(
        onPressed: onBegin,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppPalette.darkMaroon,
          backgroundColor: AppPalette.champagne,
          side: BorderSide.none,
          minimumSize: const Size.fromHeight(49),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('CREATE YOUR PROFILE', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, letterSpacing: 1, fontWeight: FontWeight.w800)),
          SizedBox(width: 9),
          Icon(Icons.arrow_forward_rounded, size: 16),
        ]),
      )),
    ]),
  );
}

class _LandingFooter extends StatelessWidget {
  const _LandingFooter({required this.onSignIn});
  final VoidCallback onSignIn;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 4, 22, 25),
    child: Column(children: [
      const Text('VEDICVIVAH', style: TextStyle(fontSize: 14, letterSpacing: 2.3, color: AppPalette.darkMaroon, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      const Text('A more meaningful beginning.', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, color: AppPalette.secondary)),
      const SizedBox(height: 13),
      TextButton(onPressed: onSignIn, child: const Text('Already registered? Sign in', style: TextStyle(fontFamily: 'sans-serif', fontSize: 10, fontWeight: FontWeight.w700))),
      const Divider(color: AppPalette.border),
      const SizedBox(height: 8),
      const Text('© VedicVivah', style: TextStyle(fontFamily: 'sans-serif', fontSize: 9, color: AppPalette.secondary)),
    ]),
  );
}
