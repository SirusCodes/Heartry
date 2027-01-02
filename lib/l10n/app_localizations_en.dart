// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Heartry';

  @override
  String get themeSystemDefault => 'System Default';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeBlack => 'Black';

  @override
  String get languageTitle => 'Language';

  @override
  String get languageSystemDefault => 'System Default';

  @override
  String get languageEnglish => 'English';

  @override
  String conflictsToResolve(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count conflicts to resolve',
      one: '1 conflict to resolve',
    );
    return '$_temp0';
  }

  @override
  String conflictsNeedAttention(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count conflicts need attention',
      one: '1 conflict needs attention',
    );
    return '$_temp0';
  }

  @override
  String restoreFoundBackups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Found $count available backups',
      one: 'Found 1 available backup',
    );
    return '$_temp0';
  }

  @override
  String get restoreIdleMessage => 'Would you like to restore a backup?';

  @override
  String get restoreSearchingMessage => 'Searching for backups...';

  @override
  String restorePreviewMessage(String date) {
    return 'Backup preview for $date';
  }

  @override
  String get restoreNotFoundMessage => 'No backups found';

  @override
  String get restoreRestoringMessage => 'Restoring...';

  @override
  String get restoreSuccessMessage => 'Restored successfully';

  @override
  String restoreErrorMessage(String error) {
    return 'Error: $error';
  }

  @override
  String get entityTypePoem => 'Poem';

  @override
  String get entityTypeTemplate => 'Template';

  @override
  String get entityTypePreferences => 'Preferences';

  @override
  String drivePermissionDenied(String error) {
    return 'Drive backup permission was not granted: $error';
  }

  @override
  String get welcomePoemTitle => 'Welcome!!🎉';

  @override
  String welcomePoemBody(String name) {
    return 'Hey $name, thanks for using Heartry. 🤗\n\nEverything that you ✍ will be auto saved.\n\nPress and hold this card to access toolbar. 😊\nYou can access Reader Mode, Share and Edit from it.\n\n**Reader Mode**\nSometimes keyboards can be annoying.\nPress and hold on card, and click on eye button.\nNow that keyboard will never disturb you. 😇\n\n**Share**\nYou can share poem in 2 ways.\n1. As Text 🆎 (For Messages)\n2. As Photos 📷 (For Stories)\n';
  }

  @override
  String get notificationBackupChannelName => 'Backup Notifications';

  @override
  String get notificationBackupSuccessTitle => 'Your data is safe! 🎉';

  @override
  String notificationBackupSuccessBody(String dateTime) {
    return 'Backup successful at $dateTime';
  }

  @override
  String get notificationBackupFailedTitle => 'Backup failed';

  @override
  String get notificationBackupFailedBody => 'Automatic backup failed. Please try again later.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsProfileTitle => 'Profile';

  @override
  String get settingsProfileSubtitle => 'Name and picture';

  @override
  String get settingsPersonalizeTitle => 'Personalize';

  @override
  String get settingsPersonalizeSubtitle => 'Theme and defaults';

  @override
  String get settingsBackupSyncTitle => 'Backup & Sync';

  @override
  String get settingsBackupSyncSubtitle => 'Cloud sync and Google Drive backup';

  @override
  String get settingsBinTitle => 'Bin';

  @override
  String get settingsBinSubtitle => 'Restore from bin or delete permanently';

  @override
  String get settingsAboutTitle => 'About';

  @override
  String get settingsAboutSubtitle => 'App info and development';

  @override
  String get personalizeTitle => 'Personalize';

  @override
  String get personalizeThemeSectionTitle => 'THEME';

  @override
  String get personalizeThemeTitle => 'Theme';

  @override
  String get personalizeAccentColorTitle => 'Accent Color';

  @override
  String get personalizeSelectThemeTitle => 'Select Theme';

  @override
  String get personalizeLanguageSectionTitle => 'LANGUAGE';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileNameLabel => 'Name';

  @override
  String get profileNoNameError => 'Please enter your name...';

  @override
  String get profileAddFromGallery => 'Add from gallery';

  @override
  String get profileCaptureFromCamera => 'Capture from camera';

  @override
  String get profileRemove => 'Remove profile';

  @override
  String get profilePermissionDenied => 'Permission denied';

  @override
  String get aboutTitle => 'About';

  @override
  String get aboutContributorsSectionTitle => 'CONTRIBUTORS';

  @override
  String get aboutRoleLeadDeveloper => 'Lead Developer';

  @override
  String get aboutOthersSectionTitle => 'OTHERS';

  @override
  String get aboutChangelogTitle => 'Change log';

  @override
  String get aboutChangelogSubtitle => 'Changes made to the project.';

  @override
  String get aboutChangelogLinkName => 'Changelogs';

  @override
  String get aboutPrivacyStatementTitle => 'Privacy statement';

  @override
  String get aboutPrivacyStatementSubtitle => 'Our commitment towards privacy.';

  @override
  String get aboutPrivacyStatementLinkName => 'Privacy Statement';

  @override
  String get aboutVersionTitle => 'Version';

  @override
  String get aboutVersionUnavailable => 'Can\'t get version';

  @override
  String get aboutMadeWithLove => 'Made with ❤ in India';

  @override
  String get aboutSupportDevelopmentSectionTitle => 'SUPPORT DEVELOPMENT';

  @override
  String get aboutGithubSubtitle => 'Contribute to the project.';

  @override
  String get aboutRateAppTitle => 'Rate the app';

  @override
  String get aboutRateAppSubtitle => 'Love this app? Let us know in the Play Store!';

  @override
  String get aboutRedditTitle => 'Join Reddit Community';

  @override
  String get aboutRedditSubtitle => 'Help us by saying what\'s important to you.';

  @override
  String get aboutRedditLinkName => 'Reddit Community';

  @override
  String get aboutFeatureRequestTitle => 'Send us Feature request';

  @override
  String get aboutFeatureRequestSubtitle => 'Tell us what new features you want in future updates.';

  @override
  String get aboutFeatureRequestLinkName => 'Feature request email';

  @override
  String get aboutReportBugTitle => 'Report a bug';

  @override
  String get aboutReportBugSubtitle => 'App is not working as expected? Send us a bug report.';

  @override
  String get aboutReportBugLinkName => 'Bug report email';

  @override
  String get aboutShareTitle => 'Share';

  @override
  String get aboutShareSubtitle => 'Share it with your friends and family.';

  @override
  String get aboutShareMessage =>
      'Hey, kindly checkout Heartry - An app for Writers on playstore at https://play.google.com/store/apps/details?id=com.darshan.heartry';

  @override
  String get commonUseDynamicTheme => 'Use Dynamic theme';

  @override
  String get commonSelectColor => 'Select color';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonOk => 'Ok';

  @override
  String get commonSelectColorShade => 'Select color shade';

  @override
  String get commonSelectTonalShade => 'Select tonal shade';

  @override
  String get commonCustomizeGradient => 'Customize Gradient';

  @override
  String get commonBack => 'Back';

  @override
  String get commonSaveCustomTemplateTitle => 'Save Custom Template';

  @override
  String get commonTemplateNameLabel => 'Template Name';

  @override
  String get commonTemplateNameHint => 'e.g., Cool Blur Vignette';

  @override
  String get commonSave => 'Save';

  @override
  String commonTemplateSaved(String name) {
    return 'Template \"$name\" saved successfully!';
  }

  @override
  String get commonShareAsText => 'Share as Text';

  @override
  String get commonShareAsImage => 'Share as Image';

  @override
  String get introSkip => 'Skip';

  @override
  String get introBack => 'Back';

  @override
  String get introNext => 'Next';

  @override
  String get introGetStarted => 'Get Started';

  @override
  String get introWelcomeTitle => 'Welcome!';

  @override
  String get introWelcomeTagline => 'Heart + Poetry = Heartry';

  @override
  String get introWelcomeSubtitle => 'A calm space to write, design, and keep your poems safe.';

  @override
  String get introWriteShareTitle => 'Write & Share Beautifully';

  @override
  String get introFeatureDistractionFreeTitle => 'Distraction-free writing';

  @override
  String get introFeatureDistractionFreeDescription => 'A clean editor with auto-save so no line is ever lost.';

  @override
  String get introFeatureReaderModeTitle => 'Reader Mode';

  @override
  String get introFeatureReaderModeDescription => 'Read your poems peacefully without keyboard clutter.';

  @override
  String get introFeaturePoemImagesTitle => 'Poem images & templates';

  @override
  String get introFeaturePoemImagesDescription =>
      'Turn poems into shareable images with custom fonts, gradients, and frames.';

  @override
  String get introSyncBackupTitle => 'Always Safe & In Sync';

  @override
  String get introFeatureCloudSyncTitle => 'Heartry Cloud Sync';

  @override
  String get introFeatureCloudSyncDescription => 'Keep poems, templates, and settings synced across your devices.';

  @override
  String get introFeatureDriveBackupTitle => 'Google Drive backups';

  @override
  String get introFeatureDriveBackupDescription =>
      'Automatic snapshots to your own Google Drive, ready to restore anytime.';

  @override
  String get introFeatureOfflineTitle => 'Offline-first & private';

  @override
  String get introFeatureOfflineDescription => 'Works without an account; you choose what leaves your device.';

  @override
  String poemsEnableCloudSyncError(String error) {
    return 'Could not enable Cloud Sync: $error';
  }

  @override
  String get poemsChangelogsTitle => 'Changelogs';

  @override
  String get poemsChangelogsFetchError => 'Cannot fetch changelogs';

  @override
  String get poemsOpenChangelogsInBrowser => 'Open changelogs in browser';

  @override
  String get poemsClose => 'Close';

  @override
  String get poemsJoinRedditCommunity => 'Join Reddit Community';

  @override
  String poemsSyncConflictsTooltip(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sync conflicts',
      one: '1 sync conflict',
    );
    return '$_temp0';
  }

  @override
  String get poemsUnknownAuthor => 'Unknown';

  @override
  String get poemsMoveToBinFailed => 'Couldn\'t move to bin';

  @override
  String get poemsMovedToBin => 'Moved to bin';

  @override
  String get poemsEmptyState => 'No poems yet...';

  @override
  String get poemsSyncPromptTitle => 'Back up & sync your poems';

  @override
  String get poemsSyncPromptDescription =>
      'Sign in with Google to set up Heartry Cloud Sync or Google Drive Backup. Google Drive permission is only requested if you choose Drive Backup.';

  @override
  String get poemsContinueWithGoogle => 'Continue with Google';

  @override
  String get poemsNotNow => 'Not now';

  @override
  String get binTitle => 'Bin';

  @override
  String get binRestoredFromBin => 'Restored from bin';

  @override
  String get binDeletePermanentlyTitle => 'Do you really want to delete them permanently?';

  @override
  String get binDeletePermanentlyContent =>
      'There would be no other way to get back your poems once deleted permanently. Are you really sure?';

  @override
  String get binYes => 'Yes';

  @override
  String get binNo => 'No';

  @override
  String get binDeleteFailed => 'Couldn\'t delete';

  @override
  String get binDeleted => 'Deleted';

  @override
  String get binEmptyState => 'No poems in bin';

  @override
  String get writingTitleHint => 'Title';

  @override
  String get writingBodyPlaceholder => 'Start writing your heart out....';

  @override
  String get writingAnonymousAuthor => 'Anonymous';

  @override
  String get readerErrorTitle => 'Error';

  @override
  String get readerPoemNotFound => 'Poem not found';

  @override
  String get readerGoBackHome => 'Go back to home';

  @override
  String get readerNoTitle => 'No title';

  @override
  String get readerRestoreFailed => 'Couldn\'t restore';

  @override
  String get readerRestored => 'Restored';

  @override
  String imageTemplateUpdated(String name) {
    return 'Template \"$name\" updated successfully!';
  }

  @override
  String get imageTemplatesOption => 'Templates';

  @override
  String get imageChangeTemplateTooltip => 'Change Template';

  @override
  String get imageCreateFailed => 'Couldn\'t create the image, please try again.';

  @override
  String get imageShareTypeTitle => 'How would you like to share?';

  @override
  String get imageShareAll => 'Share all';

  @override
  String get imageShareInParts => 'Share in parts';

  @override
  String get imageShareCaption =>
      'Made using Heartry 💜\nDownload at https://play.google.com/store/apps/details?id=com.darshan.heartry';

  @override
  String imageShareFailed(String error) {
    return 'Sharing failed: $error';
  }

  @override
  String get imageChooseTemplateTitle => 'Choose Template';

  @override
  String get imageCreateCustomTemplate => 'Create Custom';

  @override
  String get imageSaveCurrentTemplate => 'Save Current';

  @override
  String get imageDefaultTemplateName => 'My Custom Style';

  @override
  String get imageTemplateNameRequired => 'Please enter a template name';

  @override
  String get imagePreviewTitle => 'Heartry Preview';

  @override
  String get imagePreviewPoet => 'Poet Name';

  @override
  String get imagePreviewBody =>
      'This is a live preview of your custom template.\n\nAdjust the configurations below to design it.';

  @override
  String get imageCreateTemplateTitle => 'Create Template';

  @override
  String get imageSaveTemplateTooltip => 'Save Template';

  @override
  String get imageTemplateIdentityHeading => 'Template Identity';

  @override
  String get imageTemplateNameLabel => 'Template Name';

  @override
  String get imageBackgroundStyleHeading => 'Background Style';

  @override
  String get imageStyleSolid => 'Solid';

  @override
  String get imageStyleGradient => 'Gradient';

  @override
  String get imageStyleImage => 'Image';

  @override
  String get imageOverlayStyleHeading => 'Overlay Style';

  @override
  String get imageStyleNone => 'None';

  @override
  String get imageStyleBubble => 'Bubble';

  @override
  String get imageStyleBlur => 'Blur';

  @override
  String get imageStyleTranslucent => 'Translucent';

  @override
  String get imageStyleBlurAndTranslucent => 'Blur + Translucent';

  @override
  String get imageFrameStyleHeading => 'Frame Style';

  @override
  String get imageStyleFrostedGlass => 'Frosted Glass';

  @override
  String get imageOuterPaddingHeading => 'Outer Padding';

  @override
  String get imageHorizontalOuterPadding => 'Horizontal Outer Padding';

  @override
  String get imageVerticalOuterPadding => 'Vertical Outer Padding';

  @override
  String get imageInnerPaddingHeading => 'Inner Padding';

  @override
  String get imageHorizontalInnerPadding => 'Horizontal Inner Padding';

  @override
  String get imageVerticalInnerPadding => 'Vertical Inner Padding';

  @override
  String imagePaddingValuePx(String value) {
    return '$value px';
  }

  @override
  String get shareImagesTitle => 'Share Images';

  @override
  String get restoreSkip => 'Skip';

  @override
  String get restoreNext => 'Next';

  @override
  String get restoreCheckBackups => 'Check backups';

  @override
  String get restoreSelectBackupTitle => 'Select Backup';

  @override
  String get restoreLoadingBackups => 'Loading backups...';

  @override
  String get restoreAvailableBackups => 'Available Backups';

  @override
  String get restoreAvailableBackupsSubtitle => 'Select a backup to view its poems and restore.';

  @override
  String get restorePreviewAndRestore => 'Preview & Restore';

  @override
  String restoreBackupId(String backupId) {
    return 'Backup ID: $backupId';
  }

  @override
  String get restoreBackupRestoredSuccess => 'Backup restored successfully!';

  @override
  String get restorePreviewTitle => 'Backup Content Preview';

  @override
  String get restoreRestoringData => 'Restoring data...';

  @override
  String get restoreRestoredSuccessExclamation => 'Restored successfully!';

  @override
  String get restoreLoadingPreview => 'Loading preview...';

  @override
  String get restoreBack => 'Back';

  @override
  String get restoreFetchingContents => 'Fetching backup contents...';

  @override
  String restoreFailedToLoadPreview(String error) {
    return 'Failed to load preview: $error';
  }

  @override
  String get restoreRetry => 'Retry';

  @override
  String get restoreNoPreviewData => 'No preview data available';

  @override
  String get restoreNoPoemsInBackup => 'No poems in this backup';

  @override
  String get restoreConfirmRestore => 'Confirm Restore';

  @override
  String get syncSetupRestoreDialogTitle => 'Restore from Google Drive?';

  @override
  String get syncSetupRestoreDialogBody =>
      'If you have previous poems backed up to Google Drive, enable Google Drive Backup so we can check and restore them.\n\nYou can also turn this on later in Settings.';

  @override
  String get syncSetupSkipWithoutDrive => 'Skip without Drive';

  @override
  String get syncSetupContinueWithoutDrive => 'Continue without Drive';

  @override
  String get syncSetupEnableDriveAndCheck => 'Enable Drive & Check';

  @override
  String get syncSetupDefaultUserName => 'User';

  @override
  String syncSetupSaveFailed(String error) {
    return 'Failed to save sync settings: $error';
  }

  @override
  String syncSetupCheckDriveFailed(String error) {
    return 'Could not check Drive backups: $error';
  }

  @override
  String get syncSetupCloseTooltip => 'Close';

  @override
  String get syncSetupTitle => 'Set up Backup & Sync';

  @override
  String get syncSetupSubtitle =>
      'Choose how you would like to keep your poems safe. You can change these anytime in Settings.';

  @override
  String get syncSetupCloudSyncTitle => 'Heartry Cloud Sync';

  @override
  String get syncSetupCloudSyncSubtitle =>
      'Sync poems, templates, and settings across devices. No Google Drive permission needed.';

  @override
  String get syncSetupDriveBackupTitle => 'Google Drive Backup';

  @override
  String get syncSetupDriveBackupOnboardingSubtitle =>
      'Back up snapshots and restore previous work from your Google Drive. Will ask for Google Drive permission.';

  @override
  String get syncSetupDriveBackupSubtitle =>
      'Back up snapshots to your Google Drive. Will ask for Google Drive permission.';

  @override
  String get syncSetupPrivacyPrefix => 'By continuing you accept our ';

  @override
  String get syncSetupPrivacyStatement => 'Privacy Statement';

  @override
  String get syncSetupContinueWithGoogle => 'Continue with Google';

  @override
  String get syncSetupContinue => 'Continue';

  @override
  String get syncSetupSkipForNow => 'Skip for now';

  @override
  String get syncSetupDriveRestoreBanner =>
      'If you have previous poems backed up to Google Drive, select Google Drive Backup below to check and restore them.';

  @override
  String get syncSetupNameDialogTitle => 'What should we call you?';

  @override
  String get syncSetupNameDialogHint => 'You can enable Cloud Sync or Google Drive Backup anytime in Settings.';

  @override
  String get syncSetupNameLabel => 'Name';

  @override
  String get syncSetupNamePlaceholder => 'Your Name';

  @override
  String get syncSetupNameRequired => 'Please enter your name';

  @override
  String get syncCancel => 'Cancel';

  @override
  String get syncSetupStartWriting => 'Start Writing';

  @override
  String get syncSignOutDialogTitle => 'Sign out of Heartry?';

  @override
  String get syncSignOutDialogBody =>
      'Cloud sync and Google Drive backup will be stopped. Your local poems, templates, and preferences will stay on this device.';

  @override
  String get syncSignOut => 'Sign Out';

  @override
  String get syncCloudSyncFailedStayLocal => 'Cloud sync failed. Unsynced changes stay on this device.';

  @override
  String get syncDriveBackupFailedStayLocal => 'Drive backup failed. Unsynced changes stay on this device.';

  @override
  String get syncRemoveThisDeviceTitle => 'Remove this device?';

  @override
  String get syncRemoveDeviceTitle => 'Remove device?';

  @override
  String syncRemoveThisDeviceBody(String deviceName) {
    return 'Removing \"$deviceName\" will sign you out and disable sync on this device until you add it again. Your local poems and templates will stay on this device.';
  }

  @override
  String syncRemoveDeviceBody(String deviceName) {
    return 'Removing \"$deviceName\" will disconnect it from your Heartry account and revoke its access.';
  }

  @override
  String get syncRemoveAndSignOut => 'Remove & Sign Out';

  @override
  String get syncRemoveDevice => 'Remove Device';

  @override
  String get syncBackupInProgress => 'Backup in progress...';

  @override
  String get syncPleaseDoNotCloseApp => 'Please don\'t close the app';

  @override
  String get syncBackupFailed => 'Backup failed';

  @override
  String get syncScreenTitle => 'Backup & Sync';

  @override
  String get syncSectionHeaderSync => 'SYNC';

  @override
  String get syncSignInTitle => 'Sign in with Google to enable Heartry Cloud Sync';

  @override
  String get syncSignInSubtitle =>
      'Keep your poems, bin, custom templates, profile, and theme synced across devices. One Heartry account per device.';

  @override
  String get syncLastAccount => 'Last account';

  @override
  String get syncPrivacyPolicy => 'Privacy Policy';

  @override
  String get syncSectionHeaderAccount => 'ACCOUNT';

  @override
  String get syncSectionHeaderStatus => 'SYNC STATUS';

  @override
  String get syncStatusDisabled => 'Disabled';

  @override
  String get syncStatusNotSyncedYet => 'Not synced yet';

  @override
  String get syncStatusUpToDate => 'Up to date';

  @override
  String get syncStatusSyncing => 'Syncing...';

  @override
  String get syncEnableCloudSync => 'Enable Heartry Cloud Sync';

  @override
  String get syncEnableCloudSyncOnSubtitle => 'Sync poems, templates, and preferences across devices.';

  @override
  String get syncEnableCloudSyncOffSubtitle => 'Cloud Sync is turned off on your account.';

  @override
  String get syncSetUpCloudSync => 'Set up Cloud Sync';

  @override
  String get syncSetUpCloudSyncSubtitle => 'Choose your Cloud Sync and Google Drive Backup preferences.';

  @override
  String get syncConflictsBannerSubtitle => 'Review both versions and choose which to keep.';

  @override
  String get syncStatusLabel => 'Status';

  @override
  String get syncNowTooltip => 'Sync Now';

  @override
  String get syncLastSyncedLabel => 'Last Synced';

  @override
  String get syncSectionHeaderDriveBackup => 'GOOGLE DRIVE BACKUP';

  @override
  String get syncEnableDriveBackup => 'Enable Google Drive Backup';

  @override
  String get syncDriveDisabledSubtitle => 'Google Drive backups are disabled on all connected devices.';

  @override
  String get syncDriveLeaderThisDeviceSubtitle => 'This device handles daily Google Drive backups.';

  @override
  String syncDriveLeaderOtherDeviceSubtitle(String deviceName) {
    return 'Backups handled by $deviceName.';
  }

  @override
  String get syncDriveNoLeaderSubtitle => 'No backup device selected.';

  @override
  String get syncBackupNow => 'Backup Now';

  @override
  String get syncBackupNowSubtitle => 'Backup your data to Google Drive immediately.';

  @override
  String get syncLastBackupLabel => 'Last Backup';

  @override
  String get syncNoBackupYet => 'Have no backup yet.';

  @override
  String get syncLoading => 'Loading...';

  @override
  String get syncUnavailable => 'Unavailable';

  @override
  String get syncSectionHeaderDevices => 'CONNECTED DEVICES';

  @override
  String syncDeviceThisDevice(String deviceName) {
    return '$deviceName (This device)';
  }

  @override
  String get syncSetBackup => 'Set Backup';

  @override
  String get syncRemoveDeviceTooltip => 'Remove device';

  @override
  String syncDeviceLastSeen(String date) {
    return 'Last seen $date';
  }

  @override
  String syncDeviceBackupLeaderPrefix(String seen) {
    return 'Drive Backup Device · $seen';
  }

  @override
  String get syncAccountSwitchDialogTitle => 'Switch Heartry account?';

  @override
  String syncAccountSwitchEmails(String previousEmail, String newEmail) {
    return 'Current local account: $previousEmail\nNew account: $newEmail';
  }

  @override
  String get syncAccountSwitchAllSyncedBody =>
      'All poems and templates are synced. Nothing will be migrated — switching will clear local data on this device and set up the new account.';

  @override
  String syncUnsyncedPoemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unsynced poems',
      one: '1 unsynced poem',
    );
    return '$_temp0';
  }

  @override
  String syncUnsyncedTemplateCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unsynced templates',
      one: '1 unsynced template',
    );
    return '$_temp0';
  }

  @override
  String syncAccountSwitchUnsyncedBothBody(String poems, String templates) {
    return '$poems and $templates will be lost if you switch accounts. Nothing will be migrated.';
  }

  @override
  String syncAccountSwitchUnsyncedSingleBody(String items) {
    return '$items will be lost if you switch accounts. Nothing will be migrated.';
  }

  @override
  String get syncSeeDetails => 'See details';

  @override
  String get syncSwitchAndClearData => 'Switch & Clear Data';

  @override
  String get syncConflictsTitle => 'Sync Conflicts';

  @override
  String get syncConflictsAllResolved => 'All conflicts resolved!';

  @override
  String get syncUntitledPoem => 'Untitled Poem';

  @override
  String get syncProfileAndThemePrefs => 'Profile & Theme Preferences';

  @override
  String syncConflictSubtitlePurged(String entityLabel, String detectedDate) {
    return '$entityLabel · Purged from cloud · Detected $detectedDate';
  }

  @override
  String syncConflictSubtitle(String entityLabel, String detectedDate) {
    return '$entityLabel · Detected $detectedDate';
  }

  @override
  String get syncResolveConflictError => 'Could not resolve conflict. Please try again.';

  @override
  String get syncResolveConflictTitle => 'Resolve Sync Conflict';

  @override
  String syncFailedToLoadConflict(String error) {
    return 'Failed to load conflict: $error';
  }

  @override
  String get syncConflictTitle => 'Conflict';

  @override
  String get syncConflictNotFound => 'Conflict not found';

  @override
  String get syncBackToConflicts => 'Back to Conflicts';

  @override
  String syncEntityConflictTitle(String entityLabel) {
    return '$entityLabel Conflict';
  }

  @override
  String get syncInvalidConflictPayload => 'Unable to read conflict details because the stored payload is invalid.';

  @override
  String syncResolveEntityConflictTitle(String entityLabel) {
    return 'Resolve $entityLabel Conflict';
  }

  @override
  String get syncPurgedCloudWarning =>
      'This item was deleted and purged from the cloud after 30 days. You can restore your local copy as a new item or discard it.';

  @override
  String get syncLocalVersionLabel => 'Local Version (This Device)';

  @override
  String get syncCloudVersionLabel => 'Cloud Version (Server)';

  @override
  String get syncDiscardLocal => 'Discard local';

  @override
  String get syncRestoreAsNew => 'Restore as new';

  @override
  String get syncKeepLocal => 'Keep Local';

  @override
  String get syncKeepCloud => 'Keep Cloud';

  @override
  String get syncKeepBoth => 'Keep Both';

  @override
  String get syncPurgedItemCardBody => 'This item was deleted and purged from the cloud after 30 days.';

  @override
  String syncUpdatedAt(String date) {
    return 'Updated $date';
  }

  @override
  String get syncPoemHardDeletedBadge => 'Permanently deleted in this version';

  @override
  String get syncPoemSoftDeletedBadge => 'Moved to bin in this version';

  @override
  String get syncEmptyPoem => '(empty poem)';

  @override
  String get syncUntitledTemplate => 'Untitled Template';

  @override
  String get syncTemplateDeletedBadge => 'Deleted in this version';

  @override
  String get syncDefaultChip => 'Default';

  @override
  String syncTemplateStyleDiffersCounts(int countA, int countB) {
    return 'Style differs ($countA vs $countB layers)';
  }

  @override
  String get syncTemplateStyleDiffersProps => 'Style properties differ from the other version';

  @override
  String get syncTemplateNoStyleData => 'No style data available.';

  @override
  String get syncTemplateCustomStyleData => 'Custom style data present.';

  @override
  String syncTemplateLayerCount(int count, String typeText) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count layers', one: '1 layer');
    return '$_temp0$typeText';
  }

  @override
  String get syncNotSetParen => '(not set)';

  @override
  String get syncPrefThemeLabel => 'Theme';

  @override
  String get syncPrefAccentLabel => 'Accent';

  @override
  String syncPrefAccentCustom(String hex) {
    return 'Custom (#$hex)';
  }

  @override
  String get syncPrefAccentDynamic => 'Dynamic';

  @override
  String get syncPrefProfilePhotoLabel => 'Profile Photo';

  @override
  String get syncPrefPhotoSetDiffers => 'Set (differs from other version)';

  @override
  String get syncPrefPhotoSet => 'Set';

  @override
  String get syncPrefPhotoRemoved => 'Removed';

  @override
  String get syncPrefPhotoNotSet => 'Not set';

  @override
  String get syncUnsyncedItemsTitle => 'Unsynced Items';

  @override
  String get syncUnsyncedItemsSubtitle =>
      'These poems and templates are not synced to the cloud and will be lost if you switch accounts. Nothing will be migrated.';

  @override
  String syncUnsyncedPoemsHeader(int count) {
    return 'POEMS ($count)';
  }

  @override
  String get syncUntitledPoemLower => 'Untitled poem';

  @override
  String syncUnsyncedTemplatesHeader(int count) {
    return 'TEMPLATES ($count)';
  }

  @override
  String get syncUntitledTemplateLower => 'Untitled template';

  @override
  String get syncAllPoemsTemplatesSynced => 'All poems and templates are synced.';

  @override
  String get syncDeleteAccountTitle => 'Delete account & cloud data';

  @override
  String get syncDeleteAccountSubtitle =>
      'Permanently remove your account and synced data from our servers. Local data stays on this device.';

  @override
  String get syncDeleteAccountDialogTitle => 'Delete account and cloud data?';

  @override
  String get syncDeleteAccountDialogBody =>
      'This permanently deletes your Heartry account and all synced poems, templates, preferences, uploaded images, and linked devices from our servers. Your local data on this device will not be deleted. This action cannot be undone.';

  @override
  String get syncDeleteDriveBackupsCheckbox => 'Also delete Google Drive backups';

  @override
  String get syncDeleteAccountConfirm => 'Delete account';

  @override
  String get syncDeleteAccountDriveFailed =>
      'Account and cloud data deleted, but Google Drive backups could not be removed.';

  @override
  String get syncDeleteAccountSuccess => 'Your account and cloud data have been deleted. Local data was kept.';
}
