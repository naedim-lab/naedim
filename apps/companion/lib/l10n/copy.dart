import 'package:flutter/widgets.dart';

import '../core/model/settings.dart';
import 'generated/app_localizations.dart';

export 'generated/app_localizations.dart';

AppLocalizations copyFor(AppLanguage language) =>
    lookupAppLocalizations(Locale(language.code));

extension LocalizedCopy on BuildContext {
  AppLanguage get language => Localizations.localeOf(this).languageCode == 'ko'
      ? AppLanguage.ko
      : AppLanguage.en;

  AppLocalizations get copy => AppLocalizations.of(this);
}
