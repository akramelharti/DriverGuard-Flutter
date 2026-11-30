import '../models/enums.dart';

// Port of `src/i18n/translations.ts`.
//
// Flat key -> string maps. Keys are grouped by screen with dotted names.
// `translate()` falls back to English, then to the raw key, so adding a key to
// `_en` without `_fr` degrades gracefully.

const Map<String, String> _en = {
  // Generic
  'common.cancel': 'Cancel',
  'common.delete': 'Delete',
  'common.allow': 'Allow',
  'common.notNow': 'Not now',

  // Tabs
  'tab.home': 'Home',
  'tab.stats': 'Stats',
  'tab.settings': 'Settings',

  // Auth
  'auth.subtitle.signin': 'Sign in with your phone number and password.',
  'auth.subtitle.signup':
      'Create an account with your phone number and a password.',
  'auth.subtitle.reset': 'Enter your number and a new password to reset it.',
  'auth.password': 'Password',
  'auth.newPassword': 'New password',
  'auth.signin': 'Sign in',
  'auth.signup': 'Create account',
  'auth.reset': 'Reset password',
  'auth.createLink': 'New here? Create an account',
  'auth.forgot': 'Forgot password?',
  'auth.backToSignin': 'Back to sign in',
  'auth.invalidPhone': 'Enter a valid phone number, e.g. +212600000000',
  'auth.shortPassword': 'Password must be at least 6 characters.',
  'auth.confirmCode': 'Enter the code you received by SMS.',
  'auth.resetDoneTitle': 'Password reset',
  'auth.resetDoneBody': 'Sign in with your new password.',
  'auth.networkError':
      "Can't reach the server. Check your internet connection and try again.",

  // Monitor / HUD
  'hud.ear': 'EAR',
  'hud.perclos': 'PERCLOS',
  'hud.blinks': 'Blinks/min',
  'hud.eyeAspectRatio': 'Eye aspect ratio',
  'hud.headPitch': 'Head pitch',
  'hud.moreDetails': 'More details',
  'hud.hideDetails': 'Hide details',
  'hud.noFace': 'No face detected',
  'hud.noFaceHint': 'Center your head in the frame',
  'hud.detectError': 'Detection error',
  'monitor.mute': 'Mute',
  'monitor.muted': 'Muted',
  'monitor.end': 'End',
  'monitor.endTitle': 'End session?',
  'monitor.endBody': 'Stop monitoring and return home.',
  'camera.needed': 'Camera access needed',
  'camera.neededHint': 'Allow camera access to start monitoring for fatigue.',
  'camera.noFront': 'No front camera found',
  'camera.noFrontHint':
      'DriverGuard needs a front-facing camera to monitor for fatigue.',

  // Alert banner
  'alert.SAFE.label': 'Alert',
  'alert.SAFE.msg': 'Normal driving',
  'alert.WARNING.label': 'Drowsy',
  'alert.WARNING.msg': 'Eyes closing — stay focused',
  'alert.DANGER.label': 'Fatigue',
  'alert.DANGER.msg': 'Pull over immediately',

  // Settings
  'settings.eyebrow': 'Preferences',
  'settings.title': 'Settings',
  'settings.appearance': 'Appearance',
  'settings.theme': 'Theme',
  'settings.themeHint': 'Light, dark, or follow your phone.',
  'settings.theme.system': 'System',
  'settings.theme.light': 'Light',
  'settings.theme.dark': 'Dark',
  'settings.language': 'Language',
  'settings.languageHint': 'App display language.',
  'settings.sensitivity': 'Detection sensitivity',
  'settings.sensitivityHint': 'Higher sensitivity triggers more alerts.',
  'settings.sound': 'Alert sound',
  'settings.behavior': 'Behavior',
  'settings.autoStart': 'Auto-start when charging',
  'settings.autoStartHint': 'Begin monitoring when plugged in.',
  'settings.mute': 'Mute all alerts',
  'settings.muteHint': 'Visual only — no sound or vibration. Emergency SMS and call still go out.',
  'settings.contacts': 'Emergency contacts',
  'settings.contactsHint':
      "If the DANGER state lasts more than 10 seconds, we text all of these numbers at once. On Android it's sent automatically — no tap needed — once you grant the SMS permission. Up to 3.",
  'settings.contactPlaceholder': 'Contact',
  'settings.sos': 'SOS call',
  'settings.sosHint':
      'If DANGER continues past 20 seconds, DriverGuard automatically calls this number (Android, once you grant the call permission). Default is 19 (Morocco police) — set it to a trusted person for real use.',
  'settings.account': 'Account',
  'settings.signedInAs':
      'Signed in as {phone}. Your sessions sync to the cloud and stay tied to this number.',
  'settings.logout': 'Log out',
  'settings.deleteAccount': 'Delete account',
  'settings.deleteTitle': 'Delete account?',
  'settings.deleteBody':
      'This permanently deletes all your synced sessions and signs you out. This cannot be undone.',
  'settings.footerTagline': 'On-device face mesh + EAR / PERCLOS',

  // Home
  'home.eyebrow': 'Driver safety',
  'home.subtitle': 'Real-time fatigue monitoring to keep you safe on the road.',
  'home.start': 'Start',
  'home.startSub': 'Tap to monitor',
  'home.lastSession': 'Last session',
  'home.overview': 'Overview',
  'home.status': 'Status',
  'home.started': 'Started',
  'home.duration': 'Duration',
  'home.drowsyEvents': 'Drowsy events',
  'home.fatigueEvents': 'Fatigue events',
  'home.riskScore': 'Risk score',
  'home.noSessions': 'No sessions yet. Tap start to begin monitoring.',
  'home.totalSessions': 'Total sessions',
  'home.totalEvents': 'Total events',

  // Stats
  'stats.eyebrow': 'Analytics',
  'stats.title': 'Session stats',
  'stats.risk': 'Risk {score} / 100',
  'stats.session': 'Session',
  'stats.id': 'ID',
  'stats.totalAlerts': 'Total alerts',
  'stats.drowsy': 'Drowsy',
  'stats.fatigue': 'Fatigue',
  'stats.avgBlink': 'Avg blink / min',
  'stats.avgEar': 'Avg EAR',
  'stats.maxPerclos': 'Max PERCLOS',
  'stats.metrics': 'Metrics',
  'stats.timeline': 'Drowsiness timeline',
  'stats.export': 'Export report',
  'stats.exportFail': 'Export failed',
  'stats.clearTitle': 'Clear all sessions?',
  'stats.clearBody': 'This cannot be undone.',
  'stats.clear': 'Clear',
  'stats.previous': 'Previous sessions · {n}',
  'stats.eventsMeta': '{n} events',
  'stats.eventMeta': '1 event',
  'stats.noData': 'No data yet',
  'stats.noDataHint': 'Start a monitoring session to see your stats here.',
  'stats.noEvents': 'No events recorded',

  // Misc
  'common.openSettings': 'Open settings',
  'camera.alertBody':
      'DriverGuard needs the camera to monitor for fatigue. Enable it in Settings.',

  // Reminders
  'reminder.title': 'DriverGuard',
  'reminder.body': 'Time for a break — stay alert on the road.',
  'settings.reminders': 'Reminders',
  'settings.remindersHint': 'A recurring reminder to take a break.',
  'opt.off': 'Off',

  // Onboarding
  'onboarding.skip': 'Skip',
  'onboarding.next': 'Next',
  'onboarding.start': 'Get Started',
  'onboarding.welcome.title': 'Welcome to DriverGuard',
  'onboarding.welcome.body':
      'Your co-pilot against drowsy driving — alert, on-device, and always watching the road with you.',
  'onboarding.detect.title': 'Eyes on the road',
  'onboarding.detect.body':
      'On-device face tracking measures your eye closure (EAR) and PERCLOS to catch fatigue the moment it shows.',
  'onboarding.rescue.title': 'Help when it counts',
  'onboarding.rescue.body':
      'If you stop responding, DriverGuard texts your emergency contacts and can auto-call your SOS number.',
  'onboarding.privacy.title': 'Private by design',
  'onboarding.privacy.body':
      'Everything runs on your phone. Your camera feed is never recorded, saved, or uploaded — ever.',

  // Sensitivity / sound options
  'opt.low': 'Low',
  'opt.medium': 'Medium',
  'opt.high': 'High',
  'opt.beep': 'Beep',
  'opt.siren': 'Siren',
  'opt.chime': 'Chime',
};

const Map<String, String> _fr = {
  'common.cancel': 'Annuler',
  'common.delete': 'Supprimer',
  'common.allow': 'Autoriser',
  'common.notNow': 'Plus tard',

  'tab.home': 'Accueil',
  'tab.stats': 'Stats',
  'tab.settings': 'Réglages',

  'auth.subtitle.signin': 'Connectez-vous avec votre numéro et mot de passe.',
  'auth.subtitle.signup':
      'Créez un compte avec votre numéro et un mot de passe.',
  'auth.subtitle.reset': 'Entrez votre numéro et un nouveau mot de passe.',
  'auth.password': 'Mot de passe',
  'auth.newPassword': 'Nouveau mot de passe',
  'auth.signin': 'Se connecter',
  'auth.signup': 'Créer un compte',
  'auth.reset': 'Réinitialiser',
  'auth.createLink': 'Nouveau ? Créer un compte',
  'auth.forgot': 'Mot de passe oublié ?',
  'auth.backToSignin': 'Retour à la connexion',
  'auth.invalidPhone': 'Entrez un numéro valide, ex. +212600000000',
  'auth.shortPassword': 'Le mot de passe doit faire au moins 6 caractères.',
  'auth.confirmCode': 'Entrez le code reçu par SMS.',
  'auth.resetDoneTitle': 'Mot de passe réinitialisé',
  'auth.resetDoneBody': 'Connectez-vous avec votre nouveau mot de passe.',
  'auth.networkError':
      'Serveur injoignable. Vérifiez votre connexion Internet et réessayez.',

  'hud.ear': 'EAR',
  'hud.perclos': 'PERCLOS',
  'hud.blinks': 'Clign./min',
  'hud.eyeAspectRatio': 'Ouverture des yeux',
  'hud.headPitch': 'Inclinaison tête',
  'hud.moreDetails': 'Plus de détails',
  'hud.hideDetails': 'Masquer',
  'hud.noFace': 'Aucun visage détecté',
  'hud.noFaceHint': 'Centrez votre tête dans le cadre',
  'hud.detectError': 'Erreur de détection',
  'monitor.mute': 'Muet',
  'monitor.muted': 'Coupé',
  'monitor.end': 'Fin',
  'monitor.endTitle': 'Terminer la session ?',
  'monitor.endBody': 'Arrêter la surveillance et revenir à l’accueil.',
  'camera.needed': 'Accès caméra requis',
  'camera.neededHint': 'Autorisez la caméra pour surveiller la fatigue.',
  'camera.noFront': 'Pas de caméra frontale',
  'camera.noFrontHint': 'DriverGuard a besoin d’une caméra frontale.',

  'alert.SAFE.label': 'Vigilant',
  'alert.SAFE.msg': 'Conduite normale',
  'alert.WARNING.label': 'Somnolent',
  'alert.WARNING.msg': 'Yeux qui se ferment — restez concentré',
  'alert.DANGER.label': 'Fatigue',
  'alert.DANGER.msg': 'Arrêtez-vous immédiatement',

  'settings.eyebrow': 'Préférences',
  'settings.title': 'Réglages',
  'settings.appearance': 'Apparence',
  'settings.theme': 'Thème',
  'settings.themeHint': 'Clair, sombre, ou selon le téléphone.',
  'settings.theme.system': 'Système',
  'settings.theme.light': 'Clair',
  'settings.theme.dark': 'Sombre',
  'settings.language': 'Langue',
  'settings.languageHint': 'Langue d’affichage de l’app.',
  'settings.sensitivity': 'Sensibilité de détection',
  'settings.sensitivityHint': 'Une sensibilité élevée déclenche plus d’alertes.',
  'settings.sound': 'Son d’alerte',
  'settings.behavior': 'Comportement',
  'settings.autoStart': 'Démarrer en charge',
  'settings.autoStartHint': 'Surveille dès le branchement.',
  'settings.mute': 'Couper toutes les alertes',
  'settings.muteHint': 'Visuel seulement — ni son ni vibration. Le SMS et l’appel d’urgence partent quand même.',
  'settings.contacts': 'Contacts d’urgence',
  'settings.contactsHint':
      'Si l’état DANGER dure plus de 10 secondes, on envoie un SMS à tous ces numéros. Sur Android, envoi automatique (sans clic) une fois la permission SMS accordée. Jusqu’à 3.',
  'settings.contactPlaceholder': 'Contact',
  'settings.sos': 'Appel SOS',
  'settings.sosHint':
      'Si DANGER dépasse 20 secondes, DriverGuard appelle automatiquement ce numéro (Android, avec la permission d’appel). Par défaut 19 (police Maroc) — mettez une personne de confiance en usage réel.',
  'settings.account': 'Compte',
  'settings.signedInAs':
      'Connecté en tant que {phone}. Vos sessions sont synchronisées et liées à ce numéro.',
  'settings.logout': 'Se déconnecter',
  'settings.deleteAccount': 'Supprimer le compte',
  'settings.deleteTitle': 'Supprimer le compte ?',
  'settings.deleteBody':
      'Cela supprime définitivement toutes vos sessions et vous déconnecte. Irréversible.',
  'settings.footerTagline': 'Maillage facial embarqué + EAR / PERCLOS',

  'home.eyebrow': 'Sécurité conducteur',
  'home.subtitle':
      'Surveillance de la fatigue en temps réel pour votre sécurité.',
  'home.start': 'Démarrer',
  'home.startSub': 'Appuyez pour surveiller',
  'home.lastSession': 'Dernière session',
  'home.overview': 'Aperçu',
  'home.status': 'État',
  'home.started': 'Début',
  'home.duration': 'Durée',
  'home.drowsyEvents': 'Événements somnolence',
  'home.fatigueEvents': 'Événements fatigue',
  'home.riskScore': 'Score de risque',
  'home.noSessions': 'Aucune session. Appuyez sur Démarrer pour commencer.',
  'home.totalSessions': 'Sessions totales',
  'home.totalEvents': 'Événements totaux',

  'stats.eyebrow': 'Analytique',
  'stats.title': 'Stats de session',
  'stats.risk': 'Risque {score} / 100',
  'stats.session': 'Session',
  'stats.id': 'ID',
  'stats.totalAlerts': 'Alertes totales',
  'stats.drowsy': 'Somnolence',
  'stats.fatigue': 'Fatigue',
  'stats.avgBlink': 'Clign./min moy.',
  'stats.avgEar': 'EAR moyen',
  'stats.maxPerclos': 'PERCLOS max',
  'stats.metrics': 'Mesures',
  'stats.timeline': 'Chronologie de somnolence',
  'stats.export': 'Exporter le rapport',
  'stats.exportFail': 'Échec de l’export',
  'stats.clearTitle': 'Effacer toutes les sessions ?',
  'stats.clearBody': 'Cette action est irréversible.',
  'stats.clear': 'Effacer',
  'stats.previous': 'Sessions précédentes · {n}',
  'stats.eventsMeta': '{n} événements',
  'stats.eventMeta': '1 événement',
  'stats.noData': 'Aucune donnée',
  'stats.noDataHint': 'Démarrez une session pour voir vos stats ici.',
  'stats.noEvents': 'Aucun événement enregistré',

  'common.openSettings': 'Ouvrir les réglages',
  'camera.alertBody':
      'DriverGuard a besoin de la caméra pour surveiller la fatigue. Activez-la dans les Réglages.',

  'reminder.title': 'DriverGuard',
  'reminder.body': 'Faites une pause — restez vigilant sur la route.',
  'settings.reminders': 'Rappels',
  'settings.remindersHint': 'Un rappel récurrent pour faire une pause.',
  'opt.off': 'Désactivé',

  'onboarding.skip': 'Passer',
  'onboarding.next': 'Suivant',
  'onboarding.start': 'Commencer',
  'onboarding.welcome.title': 'Bienvenue sur DriverGuard',
  'onboarding.welcome.body':
      'Votre copilote contre la somnolence au volant — vigilant, sur l’appareil, toujours attentif à la route avec vous.',
  'onboarding.detect.title': 'Les yeux sur la route',
  'onboarding.detect.body':
      'Le suivi du visage sur l’appareil mesure la fermeture des yeux (EAR) et le PERCLOS pour détecter la fatigue dès qu’elle apparaît.',
  'onboarding.rescue.title': 'De l’aide au bon moment',
  'onboarding.rescue.body':
      'Si vous ne réagissez plus, DriverGuard envoie un SMS à vos contacts d’urgence et peut appeler automatiquement votre numéro SOS.',
  'onboarding.privacy.title': 'Confidentiel par conception',
  'onboarding.privacy.body':
      'Tout fonctionne sur votre téléphone. Votre flux caméra n’est jamais enregistré, sauvegardé ni envoyé — jamais.',

  'opt.low': 'Basse',
  'opt.medium': 'Moyenne',
  'opt.high': 'Haute',
  'opt.beep': 'Bip',
  'opt.siren': 'Sirène',
  'opt.chime': 'Carillon',
};

const Map<AppLanguage, Map<String, String>> translations = {
  AppLanguage.en: _en,
  AppLanguage.fr: _fr,
};
