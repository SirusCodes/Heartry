import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// The application title
  ///
  /// In en, this message translates to:
  /// **'Heartry'**
  String get appTitle;

  /// Label for the system default theme option
  ///
  /// In en, this message translates to:
  /// **'System Default'**
  String get themeSystemDefault;

  /// Label for the light theme option
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// Label for the dark theme option
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// Label for the pure black (AMOLED) theme option
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get themeBlack;

  /// Title for the language selection setting
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// Option to follow the device system language
  ///
  /// In en, this message translates to:
  /// **'System Default'**
  String get languageSystemDefault;

  /// Native display name for English
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Subtitle showing number of pending sync conflicts needing resolution
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 conflict to resolve} other{{count} conflicts to resolve}}'**
  String conflictsToResolve(int count);

  /// Sync status summary when conflicts exist
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 conflict needs attention} other{{count} conflicts need attention}}'**
  String conflictsNeedAttention(int count);

  /// Message showing how many backups were found
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Found 1 available backup} other{Found {count} available backups}}'**
  String restoreFoundBackups(int count);

  /// Initial message shown on the restore screen
  ///
  /// In en, this message translates to:
  /// **'Would you like to restore a backup?'**
  String get restoreIdleMessage;

  /// Message shown while searching Google Drive for backups
  ///
  /// In en, this message translates to:
  /// **'Searching for backups...'**
  String get restoreSearchingMessage;

  /// Message shown while previewing a backup from a specific date
  ///
  /// In en, this message translates to:
  /// **'Backup preview for {date}'**
  String restorePreviewMessage(String date);

  /// Message shown when no backups are found
  ///
  /// In en, this message translates to:
  /// **'No backups found'**
  String get restoreNotFoundMessage;

  /// Message shown while restoring a backup
  ///
  /// In en, this message translates to:
  /// **'Restoring...'**
  String get restoreRestoringMessage;

  /// Message shown when a backup restore succeeds
  ///
  /// In en, this message translates to:
  /// **'Restored successfully'**
  String get restoreSuccessMessage;

  /// Message shown when a backup operation fails
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String restoreErrorMessage(String error);

  /// User-facing label for a poem sync entity
  ///
  /// In en, this message translates to:
  /// **'Poem'**
  String get entityTypePoem;

  /// User-facing label for a template sync entity
  ///
  /// In en, this message translates to:
  /// **'Template'**
  String get entityTypeTemplate;

  /// User-facing label for preferences sync entity
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get entityTypePreferences;

  /// SnackBar message shown when Google Drive backup permission fails or is denied
  ///
  /// In en, this message translates to:
  /// **'Drive backup permission was not granted: {error}'**
  String drivePermissionDenied(String error);

  /// Title of the initial welcome poem seeded on onboarding
  ///
  /// In en, this message translates to:
  /// **'Welcome!!🎉'**
  String get welcomePoemTitle;

  /// Body markdown of the initial welcome poem seeded on onboarding
  ///
  /// In en, this message translates to:
  /// **'Hey {name}, thanks for using Heartry. 🤗\n\nEverything that you ✍ will be auto saved.\n\nPress and hold this card to access toolbar. 😊\nYou can access Reader Mode, Share and Edit from it.\n\n**Reader Mode**\nSometimes keyboards can be annoying.\nPress and hold on card, and click on eye button.\nNow that keyboard will never disturb you. 😇\n\n**Share**\nYou can share poem in 2 ways.\n1. As Text 🆎 (For Messages)\n2. As Photos 📷 (For Stories)\n'**
  String welcomePoemBody(String name);

  /// Android notification channel name for automatic backups
  ///
  /// In en, this message translates to:
  /// **'Backup Notifications'**
  String get notificationBackupChannelName;

  /// Notification title when automatic backup succeeds
  ///
  /// In en, this message translates to:
  /// **'Your data is safe! 🎉'**
  String get notificationBackupSuccessTitle;

  /// Notification body when automatic backup succeeds
  ///
  /// In en, this message translates to:
  /// **'Backup successful at {dateTime}'**
  String notificationBackupSuccessBody(String dateTime);

  /// Notification title when automatic backup fails
  ///
  /// In en, this message translates to:
  /// **'Backup failed'**
  String get notificationBackupFailedTitle;

  /// Notification body when automatic backup fails
  ///
  /// In en, this message translates to:
  /// **'Automatic backup failed. Please try again later.'**
  String get notificationBackupFailedBody;

  /// Title of the settings screen
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Settings list item title for profile settings
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get settingsProfileTitle;

  /// Settings list item subtitle for profile settings
  ///
  /// In en, this message translates to:
  /// **'Name and picture'**
  String get settingsProfileSubtitle;

  /// Settings list item title for personalization settings
  ///
  /// In en, this message translates to:
  /// **'Personalize'**
  String get settingsPersonalizeTitle;

  /// Settings list item subtitle for personalization settings
  ///
  /// In en, this message translates to:
  /// **'Theme and defaults'**
  String get settingsPersonalizeSubtitle;

  /// Settings list item title for backup and sync settings
  ///
  /// In en, this message translates to:
  /// **'Backup & Sync'**
  String get settingsBackupSyncTitle;

  /// Settings list item subtitle for backup and sync settings when there are no conflicts
  ///
  /// In en, this message translates to:
  /// **'Cloud sync and Google Drive backup'**
  String get settingsBackupSyncSubtitle;

  /// Settings list item title for the bin screen
  ///
  /// In en, this message translates to:
  /// **'Bin'**
  String get settingsBinTitle;

  /// Settings list item subtitle for the bin screen
  ///
  /// In en, this message translates to:
  /// **'Restore from bin or delete permanently'**
  String get settingsBinSubtitle;

  /// Settings list item title for the about screen
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAboutTitle;

  /// Settings list item subtitle for the about screen
  ///
  /// In en, this message translates to:
  /// **'App info and development'**
  String get settingsAboutSubtitle;

  /// Title of the personalize screen
  ///
  /// In en, this message translates to:
  /// **'Personalize'**
  String get personalizeTitle;

  /// Section header for theme settings on the personalize screen
  ///
  /// In en, this message translates to:
  /// **'THEME'**
  String get personalizeThemeSectionTitle;

  /// List item title for selecting the app theme
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get personalizeThemeTitle;

  /// List item title for selecting the app accent color
  ///
  /// In en, this message translates to:
  /// **'Accent Color'**
  String get personalizeAccentColorTitle;

  /// Dialog title for choosing the app theme
  ///
  /// In en, this message translates to:
  /// **'Select Theme'**
  String get personalizeSelectThemeTitle;

  /// Section header for language settings on the personalize screen
  ///
  /// In en, this message translates to:
  /// **'LANGUAGE'**
  String get personalizeLanguageSectionTitle;

  /// Title of the profile screen
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// Input field label for the user's name on the profile screen
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get profileNameLabel;

  /// Validation error and SnackBar message shown when the user's name is empty
  ///
  /// In en, this message translates to:
  /// **'Please enter your name...'**
  String get profileNoNameError;

  /// Dialog button label to pick a profile picture from the gallery
  ///
  /// In en, this message translates to:
  /// **'Add from gallery'**
  String get profileAddFromGallery;

  /// Dialog button label to capture a profile picture using the camera
  ///
  /// In en, this message translates to:
  /// **'Capture from camera'**
  String get profileCaptureFromCamera;

  /// Dialog button label to remove the current profile picture
  ///
  /// In en, this message translates to:
  /// **'Remove profile'**
  String get profileRemove;

  /// SnackBar message shown when camera or gallery permission is denied
  ///
  /// In en, this message translates to:
  /// **'Permission denied'**
  String get profilePermissionDenied;

  /// Title of the about screen
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutTitle;

  /// Section header for contributors on the about screen
  ///
  /// In en, this message translates to:
  /// **'CONTRIBUTORS'**
  String get aboutContributorsSectionTitle;

  /// Role label for the lead developer on the about screen
  ///
  /// In en, this message translates to:
  /// **'Lead Developer'**
  String get aboutRoleLeadDeveloper;

  /// Section header for miscellaneous links and info on the about screen
  ///
  /// In en, this message translates to:
  /// **'OTHERS'**
  String get aboutOthersSectionTitle;

  /// List item title for viewing the changelog
  ///
  /// In en, this message translates to:
  /// **'Change log'**
  String get aboutChangelogTitle;

  /// List item subtitle for viewing the changelog
  ///
  /// In en, this message translates to:
  /// **'Changes made to the project.'**
  String get aboutChangelogSubtitle;

  /// Display name used when opening the changelog link fails
  ///
  /// In en, this message translates to:
  /// **'Changelogs'**
  String get aboutChangelogLinkName;

  /// List item title for viewing the privacy statement
  ///
  /// In en, this message translates to:
  /// **'Privacy statement'**
  String get aboutPrivacyStatementTitle;

  /// List item subtitle for viewing the privacy statement
  ///
  /// In en, this message translates to:
  /// **'Our commitment towards privacy.'**
  String get aboutPrivacyStatementSubtitle;

  /// Display name used when opening the privacy statement link fails
  ///
  /// In en, this message translates to:
  /// **'Privacy Statement'**
  String get aboutPrivacyStatementLinkName;

  /// List item title for displaying the app version
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get aboutVersionTitle;

  /// Fallback text shown when the app version cannot be loaded
  ///
  /// In en, this message translates to:
  /// **'Can\'\'t get version'**
  String get aboutVersionUnavailable;

  /// Footer message on the about screen
  ///
  /// In en, this message translates to:
  /// **'Made with ❤ in India'**
  String get aboutMadeWithLove;

  /// Section header for supporting development on the about screen
  ///
  /// In en, this message translates to:
  /// **'SUPPORT DEVELOPMENT'**
  String get aboutSupportDevelopmentSectionTitle;

  /// List item subtitle for the GitHub repository link
  ///
  /// In en, this message translates to:
  /// **'Contribute to the project.'**
  String get aboutGithubSubtitle;

  /// List item title for rating the app on the Play Store
  ///
  /// In en, this message translates to:
  /// **'Rate the app'**
  String get aboutRateAppTitle;

  /// List item subtitle for rating the app on the Play Store
  ///
  /// In en, this message translates to:
  /// **'Love this app? Let us know in the Play Store!'**
  String get aboutRateAppSubtitle;

  /// List item title for joining the Reddit community
  ///
  /// In en, this message translates to:
  /// **'Join Reddit Community'**
  String get aboutRedditTitle;

  /// List item subtitle for joining the Reddit community
  ///
  /// In en, this message translates to:
  /// **'Help us by saying what\'\'s important to you.'**
  String get aboutRedditSubtitle;

  /// Display name used when opening the Reddit community link fails
  ///
  /// In en, this message translates to:
  /// **'Reddit Community'**
  String get aboutRedditLinkName;

  /// List item title for sending a feature request email
  ///
  /// In en, this message translates to:
  /// **'Send us Feature request'**
  String get aboutFeatureRequestTitle;

  /// List item subtitle for sending a feature request email
  ///
  /// In en, this message translates to:
  /// **'Tell us what new features you want in future updates.'**
  String get aboutFeatureRequestSubtitle;

  /// Display name used when opening the feature request email fails
  ///
  /// In en, this message translates to:
  /// **'Feature request email'**
  String get aboutFeatureRequestLinkName;

  /// List item title for sending a bug report email
  ///
  /// In en, this message translates to:
  /// **'Report a bug'**
  String get aboutReportBugTitle;

  /// List item subtitle for sending a bug report email
  ///
  /// In en, this message translates to:
  /// **'App is not working as expected? Send us a bug report.'**
  String get aboutReportBugSubtitle;

  /// Display name used when opening the bug report email fails
  ///
  /// In en, this message translates to:
  /// **'Bug report email'**
  String get aboutReportBugLinkName;

  /// List item title for sharing the app
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get aboutShareTitle;

  /// List item subtitle for sharing the app
  ///
  /// In en, this message translates to:
  /// **'Share it with your friends and family.'**
  String get aboutShareSubtitle;

  /// Message text shared when recommending the app to others
  ///
  /// In en, this message translates to:
  /// **'Hey, kindly checkout Heartry - An app for Writers on playstore at https://play.google.com/store/apps/details?id=com.darshan.heartry'**
  String get aboutShareMessage;

  /// Switch label in the color picker dialog to enable dynamic system colors
  ///
  /// In en, this message translates to:
  /// **'Use Dynamic theme'**
  String get commonUseDynamicTheme;

  /// Heading in the accent color picker dialog
  ///
  /// In en, this message translates to:
  /// **'Select color'**
  String get commonSelectColor;

  /// Common cancel button label
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// Common OK confirmation button label
  ///
  /// In en, this message translates to:
  /// **'Ok'**
  String get commonOk;

  /// Subheading in the color palette selector dialog
  ///
  /// In en, this message translates to:
  /// **'Select color shade'**
  String get commonSelectColorShade;

  /// Tonal palette subheading in the color palette selector dialog
  ///
  /// In en, this message translates to:
  /// **'Select tonal shade'**
  String get commonSelectTonalShade;

  /// Header text for the gradient palette selector
  ///
  /// In en, this message translates to:
  /// **'Customize Gradient'**
  String get commonCustomizeGradient;

  /// Tooltip label for the back navigation button
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// Dialog title for saving a custom image template
  ///
  /// In en, this message translates to:
  /// **'Save Custom Template'**
  String get commonSaveCustomTemplateTitle;

  /// Input field label for the custom template name
  ///
  /// In en, this message translates to:
  /// **'Template Name'**
  String get commonTemplateNameLabel;

  /// Hint text for the custom template name input field
  ///
  /// In en, this message translates to:
  /// **'e.g., Cool Blur Vignette'**
  String get commonTemplateNameHint;

  /// Common save button label
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// SnackBar message shown after saving a custom template
  ///
  /// In en, this message translates to:
  /// **'Template \"{name}\" saved successfully!'**
  String commonTemplateSaved(String name);

  /// Option label to share a poem as plain text
  ///
  /// In en, this message translates to:
  /// **'Share as Text'**
  String get commonShareAsText;

  /// Option label to share a poem as a rendered image
  ///
  /// In en, this message translates to:
  /// **'Share as Image'**
  String get commonShareAsImage;

  /// Button label to skip onboarding intro
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get introSkip;

  /// Button label to go to the previous intro slide
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get introBack;

  /// Button label to go to the next intro slide
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get introNext;

  /// Button label on the final intro slide to proceed to setup
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get introGetStarted;

  /// Main heading on the welcome intro slide
  ///
  /// In en, this message translates to:
  /// **'Welcome!'**
  String get introWelcomeTitle;

  /// Tagline shown on the welcome intro slide
  ///
  /// In en, this message translates to:
  /// **'Heart + Poetry = Heartry'**
  String get introWelcomeTagline;

  /// Subtitle describing Heartry on the welcome intro slide
  ///
  /// In en, this message translates to:
  /// **'A calm space to write, design, and keep your poems safe.'**
  String get introWelcomeSubtitle;

  /// Heading on the writing and sharing features intro slide
  ///
  /// In en, this message translates to:
  /// **'Write & Share Beautifully'**
  String get introWriteShareTitle;

  /// Feature title for the distraction-free editor
  ///
  /// In en, this message translates to:
  /// **'Distraction-free writing'**
  String get introFeatureDistractionFreeTitle;

  /// Feature description for the distraction-free editor
  ///
  /// In en, this message translates to:
  /// **'A clean editor with auto-save so no line is ever lost.'**
  String get introFeatureDistractionFreeDescription;

  /// Feature title for Reader Mode
  ///
  /// In en, this message translates to:
  /// **'Reader Mode'**
  String get introFeatureReaderModeTitle;

  /// Feature description for Reader Mode
  ///
  /// In en, this message translates to:
  /// **'Read your poems peacefully without keyboard clutter.'**
  String get introFeatureReaderModeDescription;

  /// Feature title for poem image generation and templates
  ///
  /// In en, this message translates to:
  /// **'Poem images & templates'**
  String get introFeaturePoemImagesTitle;

  /// Feature description for poem image generation and templates
  ///
  /// In en, this message translates to:
  /// **'Turn poems into shareable images with custom fonts, gradients, and frames.'**
  String get introFeaturePoemImagesDescription;

  /// Heading on the sync and backup features intro slide
  ///
  /// In en, this message translates to:
  /// **'Always Safe & In Sync'**
  String get introSyncBackupTitle;

  /// Feature title for Heartry Cloud Sync
  ///
  /// In en, this message translates to:
  /// **'Heartry Cloud Sync'**
  String get introFeatureCloudSyncTitle;

  /// Feature description for Heartry Cloud Sync
  ///
  /// In en, this message translates to:
  /// **'Keep poems, templates, and settings synced across your devices.'**
  String get introFeatureCloudSyncDescription;

  /// Feature title for Google Drive backups
  ///
  /// In en, this message translates to:
  /// **'Google Drive backups'**
  String get introFeatureDriveBackupTitle;

  /// Feature description for Google Drive backups
  ///
  /// In en, this message translates to:
  /// **'Automatic snapshots to your own Google Drive, ready to restore anytime.'**
  String get introFeatureDriveBackupDescription;

  /// Feature title for offline-first privacy
  ///
  /// In en, this message translates to:
  /// **'Offline-first & private'**
  String get introFeatureOfflineTitle;

  /// Feature description for offline-first privacy
  ///
  /// In en, this message translates to:
  /// **'Works without an account; you choose what leaves your device.'**
  String get introFeatureOfflineDescription;

  /// SnackBar error message when enabling Cloud Sync fails
  ///
  /// In en, this message translates to:
  /// **'Could not enable Cloud Sync: {error}'**
  String poemsEnableCloudSyncError(String error);

  /// Heading for the changelogs dialog
  ///
  /// In en, this message translates to:
  /// **'Changelogs'**
  String get poemsChangelogsTitle;

  /// Error message when changelogs fail to load
  ///
  /// In en, this message translates to:
  /// **'Cannot fetch changelogs'**
  String get poemsChangelogsFetchError;

  /// Button label to open changelogs externally in browser
  ///
  /// In en, this message translates to:
  /// **'Open changelogs in browser'**
  String get poemsOpenChangelogsInBrowser;

  /// Button label or tooltip to close a dialog or bottom sheet
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get poemsClose;

  /// Button label to open the Heartry Reddit community
  ///
  /// In en, this message translates to:
  /// **'Join Reddit Community'**
  String get poemsJoinRedditCommunity;

  /// Tooltip on the sync conflicts badge icon in the poems app bar
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 sync conflict} other{{count} sync conflicts}}'**
  String poemsSyncConflictsTooltip(int count);

  /// Fallback author name when sharing a poem without a configured poet name
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get poemsUnknownAuthor;

  /// SnackBar message when moving poem(s) to bin fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'\'t move to bin'**
  String get poemsMoveToBinFailed;

  /// SnackBar message when poem(s) are moved to bin
  ///
  /// In en, this message translates to:
  /// **'Moved to bin'**
  String get poemsMovedToBin;

  /// Empty state message shown when the user has no poems
  ///
  /// In en, this message translates to:
  /// **'No poems yet...'**
  String get poemsEmptyState;

  /// Title of the sync setup bottom sheet prompt
  ///
  /// In en, this message translates to:
  /// **'Back up & sync your poems'**
  String get poemsSyncPromptTitle;

  /// Description of the sync setup bottom sheet prompt
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google to set up Heartry Cloud Sync or Google Drive Backup. Google Drive permission is only requested if you choose Drive Backup.'**
  String get poemsSyncPromptDescription;

  /// Button label to sign in with Google
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get poemsContinueWithGoogle;

  /// Button label to dismiss the sync setup prompt
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get poemsNotNow;

  /// Title of the Bin screen
  ///
  /// In en, this message translates to:
  /// **'Bin'**
  String get binTitle;

  /// SnackBar message after restoring poem(s) from bin
  ///
  /// In en, this message translates to:
  /// **'Restored from bin'**
  String get binRestoredFromBin;

  /// Dialog title confirming permanent deletion of poems
  ///
  /// In en, this message translates to:
  /// **'Do you really want to delete them permanently?'**
  String get binDeletePermanentlyTitle;

  /// Dialog body warning that permanent deletion cannot be undone
  ///
  /// In en, this message translates to:
  /// **'There would be no other way to get back your poems once deleted permanently. Are you really sure?'**
  String get binDeletePermanentlyContent;

  /// Confirm button label in permanent delete dialog
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get binYes;

  /// Cancel button label in permanent delete dialog
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get binNo;

  /// SnackBar message when deleting poem(s) fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'\'t delete'**
  String get binDeleteFailed;

  /// SnackBar message when poem(s) are deleted
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get binDeleted;

  /// Empty state message shown when the bin is empty
  ///
  /// In en, this message translates to:
  /// **'No poems in bin'**
  String get binEmptyState;

  /// Hint text for the poem title field in the editor
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get writingTitleHint;

  /// Placeholder text for the poem body editor
  ///
  /// In en, this message translates to:
  /// **'Start writing your heart out....'**
  String get writingBodyPlaceholder;

  /// Fallback author name when sharing from the writing screen without a configured poet name
  ///
  /// In en, this message translates to:
  /// **'Anonymous'**
  String get writingAnonymousAuthor;

  /// AppBar title shown when ReaderScreen encounters an error
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get readerErrorTitle;

  /// Message shown when a poem cannot be found in ReaderScreen
  ///
  /// In en, this message translates to:
  /// **'Poem not found'**
  String get readerPoemNotFound;

  /// Button label to return to the poems home screen
  ///
  /// In en, this message translates to:
  /// **'Go back to home'**
  String get readerGoBackHome;

  /// Fallback display title in ReaderScreen when a poem has no title
  ///
  /// In en, this message translates to:
  /// **'No title'**
  String get readerNoTitle;

  /// SnackBar message when restoring a poem from ReaderScreen fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'\'t restore'**
  String get readerRestoreFailed;

  /// SnackBar message when a poem is restored from ReaderScreen
  ///
  /// In en, this message translates to:
  /// **'Restored'**
  String get readerRestored;

  /// SnackBar message when an existing image template is updated
  ///
  /// In en, this message translates to:
  /// **'Template \"{name}\" updated successfully!'**
  String imageTemplateUpdated(String name);

  /// Bottom bar option label for opening the templates picker
  ///
  /// In en, this message translates to:
  /// **'Templates'**
  String get imageTemplatesOption;

  /// Tooltip for the change template button
  ///
  /// In en, this message translates to:
  /// **'Change Template'**
  String get imageChangeTemplateTooltip;

  /// SnackBar message when capturing poem image(s) fails
  ///
  /// In en, this message translates to:
  /// **'Couldn\'\'t create the image, please try again.'**
  String get imageCreateFailed;

  /// Dialog title asking whether to share all images at once or in parts
  ///
  /// In en, this message translates to:
  /// **'How would you like to share?'**
  String get imageShareTypeTitle;

  /// Button label to share all generated poem images together
  ///
  /// In en, this message translates to:
  /// **'Share all'**
  String get imageShareAll;

  /// Button label to open the screen for sharing poem images individually
  ///
  /// In en, this message translates to:
  /// **'Share in parts'**
  String get imageShareInParts;

  /// Default caption text attached when sharing poem images
  ///
  /// In en, this message translates to:
  /// **'Made using Heartry 💜\nDownload at https://play.google.com/store/apps/details?id=com.darshan.heartry'**
  String get imageShareCaption;

  /// SnackBar message shown when sharing image(s) throws an error
  ///
  /// In en, this message translates to:
  /// **'Sharing failed: {error}'**
  String imageShareFailed(String error);

  /// Header title of the template selector bottom sheet
  ///
  /// In en, this message translates to:
  /// **'Choose Template'**
  String get imageChooseTemplateTitle;

  /// Button label to open the custom template creator
  ///
  /// In en, this message translates to:
  /// **'Create Custom'**
  String get imageCreateCustomTemplate;

  /// Button label to save the current template styling
  ///
  /// In en, this message translates to:
  /// **'Save Current'**
  String get imageSaveCurrentTemplate;

  /// Default name pre-filled in the custom template creator
  ///
  /// In en, this message translates to:
  /// **'My Custom Style'**
  String get imageDefaultTemplateName;

  /// SnackBar validation message when template name is empty
  ///
  /// In en, this message translates to:
  /// **'Please enter a template name'**
  String get imageTemplateNameRequired;

  /// Sample poem title used in the custom template creator preview
  ///
  /// In en, this message translates to:
  /// **'Heartry Preview'**
  String get imagePreviewTitle;

  /// Sample poet name used in the custom template creator preview
  ///
  /// In en, this message translates to:
  /// **'Poet Name'**
  String get imagePreviewPoet;

  /// Sample poem body used in the custom template creator preview
  ///
  /// In en, this message translates to:
  /// **'This is a live preview of your custom template.\n\nAdjust the configurations below to design it.'**
  String get imagePreviewBody;

  /// AppBar title of the custom template creator screen
  ///
  /// In en, this message translates to:
  /// **'Create Template'**
  String get imageCreateTemplateTitle;

  /// Tooltip for the save template action button
  ///
  /// In en, this message translates to:
  /// **'Save Template'**
  String get imageSaveTemplateTooltip;

  /// Section heading for template name in custom template creator
  ///
  /// In en, this message translates to:
  /// **'Template Identity'**
  String get imageTemplateIdentityHeading;

  /// Input field label for template name
  ///
  /// In en, this message translates to:
  /// **'Template Name'**
  String get imageTemplateNameLabel;

  /// Section heading for background layer style options
  ///
  /// In en, this message translates to:
  /// **'Background Style'**
  String get imageBackgroundStyleHeading;

  /// Chip label for solid background style
  ///
  /// In en, this message translates to:
  /// **'Solid'**
  String get imageStyleSolid;

  /// Chip label for gradient background style
  ///
  /// In en, this message translates to:
  /// **'Gradient'**
  String get imageStyleGradient;

  /// Chip label for image background style
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get imageStyleImage;

  /// Section heading for overlay layer style options
  ///
  /// In en, this message translates to:
  /// **'Overlay Style'**
  String get imageOverlayStyleHeading;

  /// Chip label for no overlay or no frame
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get imageStyleNone;

  /// Chip label for bubble overlay style
  ///
  /// In en, this message translates to:
  /// **'Bubble'**
  String get imageStyleBubble;

  /// Chip label for blur overlay style
  ///
  /// In en, this message translates to:
  /// **'Blur'**
  String get imageStyleBlur;

  /// Chip label for translucent overlay style
  ///
  /// In en, this message translates to:
  /// **'Translucent'**
  String get imageStyleTranslucent;

  /// Chip label for combined blur and translucent overlay style
  ///
  /// In en, this message translates to:
  /// **'Blur + Translucent'**
  String get imageStyleBlurAndTranslucent;

  /// Section heading for frame layer style options
  ///
  /// In en, this message translates to:
  /// **'Frame Style'**
  String get imageFrameStyleHeading;

  /// Chip label for frosted glass frame style
  ///
  /// In en, this message translates to:
  /// **'Frosted Glass'**
  String get imageStyleFrostedGlass;

  /// Section heading for outer padding sliders
  ///
  /// In en, this message translates to:
  /// **'Outer Padding'**
  String get imageOuterPaddingHeading;

  /// Slider label for horizontal outer padding
  ///
  /// In en, this message translates to:
  /// **'Horizontal Outer Padding'**
  String get imageHorizontalOuterPadding;

  /// Slider label for vertical outer padding
  ///
  /// In en, this message translates to:
  /// **'Vertical Outer Padding'**
  String get imageVerticalOuterPadding;

  /// Section heading for inner padding sliders
  ///
  /// In en, this message translates to:
  /// **'Inner Padding'**
  String get imageInnerPaddingHeading;

  /// Slider label for horizontal inner padding
  ///
  /// In en, this message translates to:
  /// **'Horizontal Inner Padding'**
  String get imageHorizontalInnerPadding;

  /// Slider label for vertical inner padding
  ///
  /// In en, this message translates to:
  /// **'Vertical Inner Padding'**
  String get imageVerticalInnerPadding;

  /// Pixel measurement display for padding sliders
  ///
  /// In en, this message translates to:
  /// **'{value} px'**
  String imagePaddingValuePx(String value);

  /// Title of the Share Images screen
  ///
  /// In en, this message translates to:
  /// **'Share Images'**
  String get shareImagesTitle;

  /// Button label to skip restoring a backup
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get restoreSkip;

  /// Button label to continue past the restore screen
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get restoreNext;

  /// Button label to check Google Drive for backups
  ///
  /// In en, this message translates to:
  /// **'Check backups'**
  String get restoreCheckBackups;

  /// AppBar title for selecting a backup to restore
  ///
  /// In en, this message translates to:
  /// **'Select Backup'**
  String get restoreSelectBackupTitle;

  /// Loading message while fetching available backups
  ///
  /// In en, this message translates to:
  /// **'Loading backups...'**
  String get restoreLoadingBackups;

  /// Heading for the list of available backups
  ///
  /// In en, this message translates to:
  /// **'Available Backups'**
  String get restoreAvailableBackups;

  /// Subtitle instructing the user to select a backup
  ///
  /// In en, this message translates to:
  /// **'Select a backup to view its poems and restore.'**
  String get restoreAvailableBackupsSubtitle;

  /// Button label to preview and restore the selected backup
  ///
  /// In en, this message translates to:
  /// **'Preview & Restore'**
  String get restorePreviewAndRestore;

  /// Subtitle displaying the backup identifier
  ///
  /// In en, this message translates to:
  /// **'Backup ID: {backupId}'**
  String restoreBackupId(String backupId);

  /// SnackBar message shown after restoring a backup
  ///
  /// In en, this message translates to:
  /// **'Backup restored successfully!'**
  String get restoreBackupRestoredSuccess;

  /// AppBar title for previewing backup contents
  ///
  /// In en, this message translates to:
  /// **'Backup Content Preview'**
  String get restorePreviewTitle;

  /// Loading message shown while restoring backup data
  ///
  /// In en, this message translates to:
  /// **'Restoring data...'**
  String get restoreRestoringData;

  /// Message shown briefly after restore completes
  ///
  /// In en, this message translates to:
  /// **'Restored successfully!'**
  String get restoreRestoredSuccessExclamation;

  /// Loading message shown while waiting for backup preview
  ///
  /// In en, this message translates to:
  /// **'Loading preview...'**
  String get restoreLoadingPreview;

  /// Button label to return to the previous backup screen
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get restoreBack;

  /// Loading message while downloading backup preview contents
  ///
  /// In en, this message translates to:
  /// **'Fetching backup contents...'**
  String get restoreFetchingContents;

  /// Error message shown when loading a backup preview fails
  ///
  /// In en, this message translates to:
  /// **'Failed to load preview: {error}'**
  String restoreFailedToLoadPreview(String error);

  /// Button label to retry a failed operation
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get restoreRetry;

  /// Empty state when backup preview model is null
  ///
  /// In en, this message translates to:
  /// **'No preview data available'**
  String get restoreNoPreviewData;

  /// Empty state when a backup contains no poems
  ///
  /// In en, this message translates to:
  /// **'No poems in this backup'**
  String get restoreNoPoemsInBackup;

  /// Button label to confirm restoring the previewed backup
  ///
  /// In en, this message translates to:
  /// **'Confirm Restore'**
  String get restoreConfirmRestore;

  /// Dialog title asking if the user wants to enable Drive backup to restore poems
  ///
  /// In en, this message translates to:
  /// **'Restore from Google Drive?'**
  String get syncSetupRestoreDialogTitle;

  /// Dialog body explaining why enabling Drive backup helps restore poems
  ///
  /// In en, this message translates to:
  /// **'If you have previous poems backed up to Google Drive, enable Google Drive Backup so we can check and restore them.\n\nYou can also turn this on later in Settings.'**
  String get syncSetupRestoreDialogBody;

  /// Button label to skip setup without enabling Google Drive backup
  ///
  /// In en, this message translates to:
  /// **'Skip without Drive'**
  String get syncSetupSkipWithoutDrive;

  /// Button label to continue setup without enabling Google Drive backup
  ///
  /// In en, this message translates to:
  /// **'Continue without Drive'**
  String get syncSetupContinueWithoutDrive;

  /// Button label to enable Google Drive backup and check for backups
  ///
  /// In en, this message translates to:
  /// **'Enable Drive & Check'**
  String get syncSetupEnableDriveAndCheck;

  /// Fallback display name when Google account has no display name
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get syncSetupDefaultUserName;

  /// SnackBar error message when saving sync setup settings fails
  ///
  /// In en, this message translates to:
  /// **'Failed to save sync settings: {error}'**
  String syncSetupSaveFailed(String error);

  /// SnackBar error message when checking Drive backups fails during setup
  ///
  /// In en, this message translates to:
  /// **'Could not check Drive backups: {error}'**
  String syncSetupCheckDriveFailed(String error);

  /// Tooltip for closing the sync setup screen
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get syncSetupCloseTooltip;

  /// Main heading on the sync setup screen
  ///
  /// In en, this message translates to:
  /// **'Set up Backup & Sync'**
  String get syncSetupTitle;

  /// Subtitle on the sync setup screen
  ///
  /// In en, this message translates to:
  /// **'Choose how you would like to keep your poems safe. You can change these anytime in Settings.'**
  String get syncSetupSubtitle;

  /// Option title for Heartry Cloud Sync
  ///
  /// In en, this message translates to:
  /// **'Heartry Cloud Sync'**
  String get syncSetupCloudSyncTitle;

  /// Option subtitle describing Heartry Cloud Sync
  ///
  /// In en, this message translates to:
  /// **'Sync poems, templates, and settings across devices. No Google Drive permission needed.'**
  String get syncSetupCloudSyncSubtitle;

  /// Option title for Google Drive Backup
  ///
  /// In en, this message translates to:
  /// **'Google Drive Backup'**
  String get syncSetupDriveBackupTitle;

  /// Option subtitle for Google Drive Backup during onboarding
  ///
  /// In en, this message translates to:
  /// **'Back up snapshots and restore previous work from your Google Drive. Will ask for Google Drive permission.'**
  String get syncSetupDriveBackupOnboardingSubtitle;

  /// Option subtitle for Google Drive Backup outside onboarding
  ///
  /// In en, this message translates to:
  /// **'Back up snapshots to your Google Drive. Will ask for Google Drive permission.'**
  String get syncSetupDriveBackupSubtitle;

  /// Prefix text before the privacy statement link
  ///
  /// In en, this message translates to:
  /// **'By continuing you accept our '**
  String get syncSetupPrivacyPrefix;

  /// Link text for the Privacy Statement
  ///
  /// In en, this message translates to:
  /// **'Privacy Statement'**
  String get syncSetupPrivacyStatement;

  /// Button label to sign in with Google and continue
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get syncSetupContinueWithGoogle;

  /// Button label to continue setup
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get syncSetupContinue;

  /// Button label to skip sync setup for now
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get syncSetupSkipForNow;

  /// Banner message reminding returning users to select Google Drive Backup to restore
  ///
  /// In en, this message translates to:
  /// **'If you have previous poems backed up to Google Drive, select Google Drive Backup below to check and restore them.'**
  String get syncSetupDriveRestoreBanner;

  /// Dialog title asking for the user's name during offline onboarding
  ///
  /// In en, this message translates to:
  /// **'What should we call you?'**
  String get syncSetupNameDialogTitle;

  /// Helper text inside the name entry dialog
  ///
  /// In en, this message translates to:
  /// **'You can enable Cloud Sync or Google Drive Backup anytime in Settings.'**
  String get syncSetupNameDialogHint;

  /// Label for the name input field or preference row
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get syncSetupNameLabel;

  /// Hint text for the name input field
  ///
  /// In en, this message translates to:
  /// **'Your Name'**
  String get syncSetupNamePlaceholder;

  /// Validation error when the name field is empty
  ///
  /// In en, this message translates to:
  /// **'Please enter your name'**
  String get syncSetupNameRequired;

  /// Cancel button label in sync and setup dialogs
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get syncCancel;

  /// Submit button label in the name entry dialog
  ///
  /// In en, this message translates to:
  /// **'Start Writing'**
  String get syncSetupStartWriting;

  /// Confirmation dialog title when signing out
  ///
  /// In en, this message translates to:
  /// **'Sign out of Heartry?'**
  String get syncSignOutDialogTitle;

  /// Confirmation dialog body when signing out
  ///
  /// In en, this message translates to:
  /// **'Cloud sync and Google Drive backup will be stopped. Your local poems, templates, and preferences will stay on this device.'**
  String get syncSignOutDialogBody;

  /// Button label to sign out
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get syncSignOut;

  /// SnackBar message when cloud sync fails during sign-out
  ///
  /// In en, this message translates to:
  /// **'Cloud sync failed. Unsynced changes stay on this device.'**
  String get syncCloudSyncFailedStayLocal;

  /// SnackBar message when Drive backup fails during sign-out
  ///
  /// In en, this message translates to:
  /// **'Drive backup failed. Unsynced changes stay on this device.'**
  String get syncDriveBackupFailedStayLocal;

  /// Confirmation dialog title when revoking the current device
  ///
  /// In en, this message translates to:
  /// **'Remove this device?'**
  String get syncRemoveThisDeviceTitle;

  /// Confirmation dialog title when revoking another device
  ///
  /// In en, this message translates to:
  /// **'Remove device?'**
  String get syncRemoveDeviceTitle;

  /// Confirmation dialog body when revoking the current device
  ///
  /// In en, this message translates to:
  /// **'Removing \"{deviceName}\" will sign you out and disable sync on this device until you add it again. Your local poems and templates will stay on this device.'**
  String syncRemoveThisDeviceBody(String deviceName);

  /// Confirmation dialog body when revoking another device
  ///
  /// In en, this message translates to:
  /// **'Removing \"{deviceName}\" will disconnect it from your Heartry account and revoke its access.'**
  String syncRemoveDeviceBody(String deviceName);

  /// Confirm button label when removing the current device
  ///
  /// In en, this message translates to:
  /// **'Remove & Sign Out'**
  String get syncRemoveAndSignOut;

  /// Confirm button label when removing another device
  ///
  /// In en, this message translates to:
  /// **'Remove Device'**
  String get syncRemoveDevice;

  /// Title and subtitle shown while a Drive backup is running
  ///
  /// In en, this message translates to:
  /// **'Backup in progress...'**
  String get syncBackupInProgress;

  /// Warning text shown inside the backup progress dialog
  ///
  /// In en, this message translates to:
  /// **'Please don\'\'t close the app'**
  String get syncPleaseDoNotCloseApp;

  /// SnackBar message shown when a manual Drive backup fails
  ///
  /// In en, this message translates to:
  /// **'Backup failed'**
  String get syncBackupFailed;

  /// Screen title for sync settings
  ///
  /// In en, this message translates to:
  /// **'Backup & Sync'**
  String get syncScreenTitle;

  /// Section header for sign-in prompt when unauthenticated
  ///
  /// In en, this message translates to:
  /// **'SYNC'**
  String get syncSectionHeaderSync;

  /// ListTile title prompting Google sign-in
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google to enable Heartry Cloud Sync'**
  String get syncSignInTitle;

  /// ListTile subtitle explaining Heartry Cloud Sync
  ///
  /// In en, this message translates to:
  /// **'Keep your poems, bin, custom templates, profile, and theme synced across devices. One Heartry account per device.'**
  String get syncSignInSubtitle;

  /// ListTile title showing the previously signed-in account
  ///
  /// In en, this message translates to:
  /// **'Last account'**
  String get syncLastAccount;

  /// ListTile title for the Privacy Policy link
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get syncPrivacyPolicy;

  /// Section header for account details
  ///
  /// In en, this message translates to:
  /// **'ACCOUNT'**
  String get syncSectionHeaderAccount;

  /// Section header for cloud sync status
  ///
  /// In en, this message translates to:
  /// **'SYNC STATUS'**
  String get syncSectionHeaderStatus;

  /// Sync status label when cloud sync is disabled
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get syncStatusDisabled;

  /// Sync status label when no sync has completed yet
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get syncStatusNotSyncedYet;

  /// Sync status label when synced and idle
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get syncStatusUpToDate;

  /// Sync status label while actively syncing
  ///
  /// In en, this message translates to:
  /// **'Syncing...'**
  String get syncStatusSyncing;

  /// Switch title to toggle Heartry Cloud Sync
  ///
  /// In en, this message translates to:
  /// **'Enable Heartry Cloud Sync'**
  String get syncEnableCloudSync;

  /// Switch subtitle when cloud sync is enabled
  ///
  /// In en, this message translates to:
  /// **'Sync poems, templates, and preferences across devices.'**
  String get syncEnableCloudSyncOnSubtitle;

  /// Switch subtitle when cloud sync is disabled
  ///
  /// In en, this message translates to:
  /// **'Cloud Sync is turned off on your account.'**
  String get syncEnableCloudSyncOffSubtitle;

  /// ListTile title to open cloud sync setup
  ///
  /// In en, this message translates to:
  /// **'Set up Cloud Sync'**
  String get syncSetUpCloudSync;

  /// ListTile subtitle for setting up cloud sync
  ///
  /// In en, this message translates to:
  /// **'Choose your Cloud Sync and Google Drive Backup preferences.'**
  String get syncSetUpCloudSyncSubtitle;

  /// Subtitle on the pending conflicts banner card
  ///
  /// In en, this message translates to:
  /// **'Review both versions and choose which to keep.'**
  String get syncConflictsBannerSubtitle;

  /// ListTile title for current sync status
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get syncStatusLabel;

  /// Tooltip for the sync now icon button
  ///
  /// In en, this message translates to:
  /// **'Sync Now'**
  String get syncNowTooltip;

  /// ListTile title for last synced timestamp
  ///
  /// In en, this message translates to:
  /// **'Last Synced'**
  String get syncLastSyncedLabel;

  /// Section header for Google Drive backup settings
  ///
  /// In en, this message translates to:
  /// **'GOOGLE DRIVE BACKUP'**
  String get syncSectionHeaderDriveBackup;

  /// Switch title to toggle Google Drive backup
  ///
  /// In en, this message translates to:
  /// **'Enable Google Drive Backup'**
  String get syncEnableDriveBackup;

  /// Subtitle when Drive backup is disabled
  ///
  /// In en, this message translates to:
  /// **'Google Drive backups are disabled on all connected devices.'**
  String get syncDriveDisabledSubtitle;

  /// Subtitle when current device is the backup leader
  ///
  /// In en, this message translates to:
  /// **'This device handles daily Google Drive backups.'**
  String get syncDriveLeaderThisDeviceSubtitle;

  /// Subtitle when another device is the backup leader
  ///
  /// In en, this message translates to:
  /// **'Backups handled by {deviceName}.'**
  String syncDriveLeaderOtherDeviceSubtitle(String deviceName);

  /// Subtitle when no device is selected for Drive backups
  ///
  /// In en, this message translates to:
  /// **'No backup device selected.'**
  String get syncDriveNoLeaderSubtitle;

  /// ListTile title to trigger an immediate Drive backup
  ///
  /// In en, this message translates to:
  /// **'Backup Now'**
  String get syncBackupNow;

  /// ListTile subtitle for manual Drive backup
  ///
  /// In en, this message translates to:
  /// **'Backup your data to Google Drive immediately.'**
  String get syncBackupNowSubtitle;

  /// ListTile title for last backup timestamp
  ///
  /// In en, this message translates to:
  /// **'Last Backup'**
  String get syncLastBackupLabel;

  /// Text shown when no Drive backup has been made yet
  ///
  /// In en, this message translates to:
  /// **'Have no backup yet.'**
  String get syncNoBackupYet;

  /// Generic loading text for backup status
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get syncLoading;

  /// Text shown when backup status cannot be loaded
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get syncUnavailable;

  /// Section header for connected devices list
  ///
  /// In en, this message translates to:
  /// **'CONNECTED DEVICES'**
  String get syncSectionHeaderDevices;

  /// Label for the current device in the connected devices list
  ///
  /// In en, this message translates to:
  /// **'{deviceName} (This device)'**
  String syncDeviceThisDevice(String deviceName);

  /// Button label to assign a device as the Drive backup leader
  ///
  /// In en, this message translates to:
  /// **'Set Backup'**
  String get syncSetBackup;

  /// Tooltip for the remove device icon button
  ///
  /// In en, this message translates to:
  /// **'Remove device'**
  String get syncRemoveDeviceTooltip;

  /// Subtitle showing when a device was last seen
  ///
  /// In en, this message translates to:
  /// **'Last seen {date}'**
  String syncDeviceLastSeen(String date);

  /// Subtitle prefix for the Drive backup leader device
  ///
  /// In en, this message translates to:
  /// **'Drive Backup Device · {seen}'**
  String syncDeviceBackupLeaderPrefix(String seen);

  /// Dialog title when switching Heartry accounts
  ///
  /// In en, this message translates to:
  /// **'Switch Heartry account?'**
  String get syncAccountSwitchDialogTitle;

  /// Shows the previous and new account emails in the switch dialog
  ///
  /// In en, this message translates to:
  /// **'Current local account: {previousEmail}\nNew account: {newEmail}'**
  String syncAccountSwitchEmails(String previousEmail, String newEmail);

  /// Account switch dialog body when all items are already synced
  ///
  /// In en, this message translates to:
  /// **'All poems and templates are synced. Nothing will be migrated — switching will clear local data on this device and set up the new account.'**
  String get syncAccountSwitchAllSyncedBody;

  /// Pluralized count of unsynced poems
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 unsynced poem} other{{count} unsynced poems}}'**
  String syncUnsyncedPoemCount(int count);

  /// Pluralized count of unsynced templates
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 unsynced template} other{{count} unsynced templates}}'**
  String syncUnsyncedTemplateCount(int count);

  /// Warning when both poems and templates are unsynced before switching accounts
  ///
  /// In en, this message translates to:
  /// **'{poems} and {templates} will be lost if you switch accounts. Nothing will be migrated.'**
  String syncAccountSwitchUnsyncedBothBody(String poems, String templates);

  /// Warning when either poems or templates are unsynced before switching accounts
  ///
  /// In en, this message translates to:
  /// **'{items} will be lost if you switch accounts. Nothing will be migrated.'**
  String syncAccountSwitchUnsyncedSingleBody(String items);

  /// Button label to view details of unsynced items
  ///
  /// In en, this message translates to:
  /// **'See details'**
  String get syncSeeDetails;

  /// Confirm button label to switch accounts and clear local data
  ///
  /// In en, this message translates to:
  /// **'Switch & Clear Data'**
  String get syncSwitchAndClearData;

  /// AppBar title for the sync conflicts list screen
  ///
  /// In en, this message translates to:
  /// **'Sync Conflicts'**
  String get syncConflictsTitle;

  /// Empty state message when there are no pending sync conflicts
  ///
  /// In en, this message translates to:
  /// **'All conflicts resolved!'**
  String get syncConflictsAllResolved;

  /// Fallback title for a poem without a title in sync conflict views
  ///
  /// In en, this message translates to:
  /// **'Untitled Poem'**
  String get syncUntitledPoem;

  /// Title for a preferences sync conflict
  ///
  /// In en, this message translates to:
  /// **'Profile & Theme Preferences'**
  String get syncProfileAndThemePrefs;

  /// Subtitle for a conflict whose cloud copy was purged
  ///
  /// In en, this message translates to:
  /// **'{entityLabel} · Purged from cloud · Detected {detectedDate}'**
  String syncConflictSubtitlePurged(String entityLabel, String detectedDate);

  /// Subtitle for a pending sync conflict
  ///
  /// In en, this message translates to:
  /// **'{entityLabel} · Detected {detectedDate}'**
  String syncConflictSubtitle(String entityLabel, String detectedDate);

  /// SnackBar error message when resolving a conflict fails
  ///
  /// In en, this message translates to:
  /// **'Could not resolve conflict. Please try again.'**
  String get syncResolveConflictError;

  /// AppBar title while loading or failing to load a sync conflict
  ///
  /// In en, this message translates to:
  /// **'Resolve Sync Conflict'**
  String get syncResolveConflictTitle;

  /// Error message when loading a sync conflict fails
  ///
  /// In en, this message translates to:
  /// **'Failed to load conflict: {error}'**
  String syncFailedToLoadConflict(String error);

  /// AppBar title when a requested conflict is not found
  ///
  /// In en, this message translates to:
  /// **'Conflict'**
  String get syncConflictTitle;

  /// Empty state when a requested conflict does not exist
  ///
  /// In en, this message translates to:
  /// **'Conflict not found'**
  String get syncConflictNotFound;

  /// Button label to return to the conflicts list
  ///
  /// In en, this message translates to:
  /// **'Back to Conflicts'**
  String get syncBackToConflicts;

  /// AppBar title for a conflict with an invalid payload
  ///
  /// In en, this message translates to:
  /// **'{entityLabel} Conflict'**
  String syncEntityConflictTitle(String entityLabel);

  /// Error text when stored conflict JSON payload cannot be decoded
  ///
  /// In en, this message translates to:
  /// **'Unable to read conflict details because the stored payload is invalid.'**
  String get syncInvalidConflictPayload;

  /// AppBar title for resolving a specific entity conflict
  ///
  /// In en, this message translates to:
  /// **'Resolve {entityLabel} Conflict'**
  String syncResolveEntityConflictTitle(String entityLabel);

  /// Warning banner explaining that a conflict item was purged from the cloud
  ///
  /// In en, this message translates to:
  /// **'This item was deleted and purged from the cloud after 30 days. You can restore your local copy as a new item or discard it.'**
  String get syncPurgedCloudWarning;

  /// Heading for the local version card in conflict detail
  ///
  /// In en, this message translates to:
  /// **'Local Version (This Device)'**
  String get syncLocalVersionLabel;

  /// Heading for the cloud version card in conflict detail
  ///
  /// In en, this message translates to:
  /// **'Cloud Version (Server)'**
  String get syncCloudVersionLabel;

  /// Action button to discard the local copy of a purged conflict
  ///
  /// In en, this message translates to:
  /// **'Discard local'**
  String get syncDiscardLocal;

  /// Action button to restore a local copy as a new item for a purged conflict
  ///
  /// In en, this message translates to:
  /// **'Restore as new'**
  String get syncRestoreAsNew;

  /// Action button to keep the local version in a conflict
  ///
  /// In en, this message translates to:
  /// **'Keep Local'**
  String get syncKeepLocal;

  /// Action button to keep the cloud version in a conflict
  ///
  /// In en, this message translates to:
  /// **'Keep Cloud'**
  String get syncKeepCloud;

  /// Action button to keep both versions in a conflict
  ///
  /// In en, this message translates to:
  /// **'Keep Both'**
  String get syncKeepBoth;

  /// Placeholder text inside the cloud card for a purged conflict
  ///
  /// In en, this message translates to:
  /// **'This item was deleted and purged from the cloud after 30 days.'**
  String get syncPurgedItemCardBody;

  /// Timestamp label for when a conflict version was last updated
  ///
  /// In en, this message translates to:
  /// **'Updated {date}'**
  String syncUpdatedAt(String date);

  /// Status badge for a hard-deleted poem version
  ///
  /// In en, this message translates to:
  /// **'Permanently deleted in this version'**
  String get syncPoemHardDeletedBadge;

  /// Status badge for a soft-deleted poem version
  ///
  /// In en, this message translates to:
  /// **'Moved to bin in this version'**
  String get syncPoemSoftDeletedBadge;

  /// Placeholder text when a poem body in conflict preview is empty
  ///
  /// In en, this message translates to:
  /// **'(empty poem)'**
  String get syncEmptyPoem;

  /// Fallback title for a template without a name in conflict preview
  ///
  /// In en, this message translates to:
  /// **'Untitled Template'**
  String get syncUntitledTemplate;

  /// Status badge for a deleted template version
  ///
  /// In en, this message translates to:
  /// **'Deleted in this version'**
  String get syncTemplateDeletedBadge;

  /// Chip label indicating a default template
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get syncDefaultChip;

  /// Label comparing layer counts between two template versions
  ///
  /// In en, this message translates to:
  /// **'Style differs ({countA} vs {countB} layers)'**
  String syncTemplateStyleDiffersCounts(int countA, int countB);

  /// Label indicating template style properties differ
  ///
  /// In en, this message translates to:
  /// **'Style properties differ from the other version'**
  String get syncTemplateStyleDiffersProps;

  /// Summary text when template JSON style data is empty
  ///
  /// In en, this message translates to:
  /// **'No style data available.'**
  String get syncTemplateNoStyleData;

  /// Summary text when template JSON style data cannot be parsed
  ///
  /// In en, this message translates to:
  /// **'Custom style data present.'**
  String get syncTemplateCustomStyleData;

  /// Pluralized layer count summary for a template
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 layer} other{{count} layers}}{typeText}'**
  String syncTemplateLayerCount(int count, String typeText);

  /// Fallback text when a preference value like name is unset
  ///
  /// In en, this message translates to:
  /// **'(not set)'**
  String get syncNotSetParen;

  /// Preference row label for theme
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get syncPrefThemeLabel;

  /// Preference row label for accent color
  ///
  /// In en, this message translates to:
  /// **'Accent'**
  String get syncPrefAccentLabel;

  /// Label for a custom accent color hex code
  ///
  /// In en, this message translates to:
  /// **'Custom (#{hex})'**
  String syncPrefAccentCustom(String hex);

  /// Label for dynamic accent color
  ///
  /// In en, this message translates to:
  /// **'Dynamic'**
  String get syncPrefAccentDynamic;

  /// Preference row label for profile photo
  ///
  /// In en, this message translates to:
  /// **'Profile Photo'**
  String get syncPrefProfilePhotoLabel;

  /// Status when profile photo is set and differs from the other version
  ///
  /// In en, this message translates to:
  /// **'Set (differs from other version)'**
  String get syncPrefPhotoSetDiffers;

  /// Status when profile photo is set
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get syncPrefPhotoSet;

  /// Status when profile photo was removed
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get syncPrefPhotoRemoved;

  /// Status when profile photo is not set
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get syncPrefPhotoNotSet;

  /// Screen title for unsynced items during account switch
  ///
  /// In en, this message translates to:
  /// **'Unsynced Items'**
  String get syncUnsyncedItemsTitle;

  /// Explanatory text on the unsynced items screen
  ///
  /// In en, this message translates to:
  /// **'These poems and templates are not synced to the cloud and will be lost if you switch accounts. Nothing will be migrated.'**
  String get syncUnsyncedItemsSubtitle;

  /// Section header showing the number of unsynced poems
  ///
  /// In en, this message translates to:
  /// **'POEMS ({count})'**
  String syncUnsyncedPoemsHeader(int count);

  /// Fallback title for an untitled poem in the unsynced items list
  ///
  /// In en, this message translates to:
  /// **'Untitled poem'**
  String get syncUntitledPoemLower;

  /// Section header showing the number of unsynced templates
  ///
  /// In en, this message translates to:
  /// **'TEMPLATES ({count})'**
  String syncUnsyncedTemplatesHeader(int count);

  /// Fallback title for an untitled template in the unsynced items list
  ///
  /// In en, this message translates to:
  /// **'Untitled template'**
  String get syncUntitledTemplateLower;

  /// Empty state when there are no unsynced poems or templates
  ///
  /// In en, this message translates to:
  /// **'All poems and templates are synced.'**
  String get syncAllPoemsTemplatesSynced;

  /// Title of the list tile to permanently delete the user account and cloud data
  ///
  /// In en, this message translates to:
  /// **'Delete account & cloud data'**
  String get syncDeleteAccountTitle;

  /// Subtitle explaining what deleting the account does
  ///
  /// In en, this message translates to:
  /// **'Permanently remove your account and synced data from our servers. Local data stays on this device.'**
  String get syncDeleteAccountSubtitle;

  /// Title of the confirmation dialog for permanent account deletion
  ///
  /// In en, this message translates to:
  /// **'Delete account and cloud data?'**
  String get syncDeleteAccountDialogTitle;

  /// Body text warning the user about permanent account deletion
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your Heartry account and all synced poems, templates, preferences, uploaded images, and linked devices from our servers. Your local data on this device will not be deleted. This action cannot be undone.'**
  String get syncDeleteAccountDialogBody;

  /// Checkbox label allowing the user to also delete Google Drive AppData backups
  ///
  /// In en, this message translates to:
  /// **'Also delete Google Drive backups'**
  String get syncDeleteDriveBackupsCheckbox;

  /// Destructive confirmation button label to delete the account and cloud data
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get syncDeleteAccountConfirm;

  /// SnackBar warning shown when Drive backup deletion fails after account deletion
  ///
  /// In en, this message translates to:
  /// **'Account and cloud data deleted, but Google Drive backups could not be removed.'**
  String get syncDeleteAccountDriveFailed;

  /// SnackBar message confirming account deletion succeeded
  ///
  /// In en, this message translates to:
  /// **'Your account and cloud data have been deleted. Local data was kept.'**
  String get syncDeleteAccountSuccess;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
