import '../../app/app_configuration.dart';
import '../../widgets/onboarding/onboarding_template.dart';

const onboardingPage2 = OnboardingPageContent(
  pageIndex: 1,
  title: publicDemo ? 'Create Your Own Project' : 'Create and Share Together',
  description: publicDemo
      ? 'Plan your materials, tools and steps. Your draft stays in this browser.'
      : 'Turn reusable materials into something useful and share your creations with the community.',
  imageAsset: 'assets/images/onboarding/onboarding_2_create_share.png',
);
