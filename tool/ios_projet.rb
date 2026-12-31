# Range dans le projet Xcode les fichiers et les cibles de la version 1.1 :
# ponts natifs, widgets, menu Partager, droits et essais.
# Usage : ruby tool/ios_projet.rb   (nécessite la gem xcodeproj ; peut être
# relancé sans risque)
require 'xcodeproj'

project = Xcodeproj::Project.open(File.expand_path('../ios/Runner.xcodeproj', __dir__))
cible = ->(nom) { project.targets.find { |t| t.name == nom } }

# Le groupe d'un dossier de ios/, créé au besoin.
groupe = lambda do |nom|
  project.main_group.children.find { |g| g.respond_to?(:path) && g.path == nom } ||
    project.main_group.new_group(nom, nom)
end

reference = lambda do |dossier, fichier|
  g = groupe.call(dossier)
  g.files.find { |f| f.path == fichier } || g.new_reference(fichier)
end

ajouter = lambda do |target, ref|
  phase = %w[.swift].include?(File.extname(ref.path)) ? target.source_build_phase : target.resources_build_phase
  phase.add_file_reference(ref, true)
end

runner = cible.call('Runner')
widget = cible.call('UneWidget')
essais = cible.call('RunnerTests')

# L'app
%w[VoixTelephone.swift Courrier.swift PrivacyInfo.xcprivacy].each { |f| ajouter.call(runner, reference.call('Runner', f)) }
reference.call('Runner', 'Runner.entitlements')

# Les widgets
%w[Manchette.swift PetitsWidgets.swift PrivacyInfo.xcprivacy].each { |f| ajouter.call(widget, reference.call('UneWidget', f)) }
reference.call('UneWidget', 'UneWidget.entitlements')
palette = reference.call('Commun', 'Journal.swift')
ajouter.call(widget, palette)

# Le menu Partager : une cible par entrée, « Nettoyer au Labo » et « Arnaque ou
# pas ? ».
menu_partager = lambda do |nom, fichiers|
  partage = cible.call(nom)
  unless partage
    partage = project.new_target(:app_extension, nom, :ios, '16.0', nil, :swift)
    # Swift lie ses bibliothèques tout seul (`import`), comme pour le widget.
    partage.frameworks_build_phase.files.to_a.each do |build_file|
      ref = build_file.file_ref
      build_file.remove_from_project
      ref.remove_from_project if ref && ref.build_files.empty?
    end
    runner.add_dependency(partage)
    embed = runner.build_phases.find { |p| p.respond_to?(:name) && p.name == 'Embed Foundation Extensions' }
    embed.add_file_reference(partage.product_reference, true)
         .settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
  end
  reference.call(nom, 'Info.plist')
  xcconfig = reference.call(nom, "#{nom}.xcconfig")
  (fichiers + [palette, reference.call('UneWidget', 'CrimsonText-SemiBold.ttf')]).each { |r| ajouter.call(partage, r) }

  partage.build_configurations.each do |config|
    config.base_configuration_reference = xcconfig
    s = config.build_settings
    s['PRODUCT_BUNDLE_IDENTIFIER'] = "be.lebienheureux.lebienheureux.#{nom}"
    s['PRODUCT_NAME'] = '$(TARGET_NAME)'
    s['INFOPLIST_FILE'] = "#{nom}/Info.plist"
    s['GENERATE_INFOPLIST_FILE'] = 'NO'
    s['SWIFT_VERSION'] = '5.0'
    s['IPHONEOS_DEPLOYMENT_TARGET'] = '16.0'
    s['TARGETED_DEVICE_FAMILY'] = '1,2'
    s['SKIP_INSTALL'] = 'YES'
    s['CODE_SIGN_STYLE'] = 'Automatic'
    s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks',
                                    '@executable_path/../../Frameworks']
  end
end

logique = %w[Nettoyeur.swift PhotoSansLieu.swift].map { |f| reference.call('PartagerLabo', f) }
menu_partager.call('PartagerLabo', logique + %w[PartagerController.swift PartagerView.swift].map { |f| reference.call('PartagerLabo', f) })

# La loupe : la page de l'app, et la lecture des captures, communes aux deux.
lecture = reference.call('Commun', 'LectureImage.swift')
loupe = [reference.call('Runner', 'Loupe.swift'), lecture]
loupe.each { |r| ajouter.call(runner, r) }
loupe_ecran = ['LoupeController.swift', '../../assets/loupe/loupe.html'].map { |f| reference.call('PartagerLoupe', f) }
menu_partager.call('PartagerLoupe', loupe_ecran + [lecture])

# Les essais du Labo et de la loupe : le même code, les mêmes cas que l'app.
cas = groupe.call('RunnerTests').files.find { |f| f.path == '../../test/nettoyeur_cas.json' } ||
      groupe.call('RunnerTests').new_reference('../../test/nettoyeur_cas.json')
(logique + loupe_ecran + [lecture, palette, cas, reference.call('RunnerTests', 'VoixTelephoneTests.swift'), reference.call('RunnerTests', 'LoupeTests.swift')]).each { |r| ajouter.call(essais, r) }

# Le menu Partager demande iOS 16, ses essais aussi.
essais.build_configurations.each { |c| c.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '16.0' }

# L'espace partagé entre l'app et ses widgets
{ runner => 'Runner/Runner.entitlements', widget => 'UneWidget/UneWidget.entitlements' }.each do |t, droits|
  t.build_configurations.each { |c| c.build_settings['CODE_SIGN_ENTITLEMENTS'] = droits }
end

project.save
puts project.targets.map { |t| "#{t.name} : #{t.source_build_phase.files.map(&:display_name).join(', ')}" }
