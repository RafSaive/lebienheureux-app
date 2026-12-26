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
%w[VoixTelephone.swift Courrier.swift Voiture.swift PrivacyInfo.xcprivacy].each { |f| ajouter.call(runner, reference.call('Runner', f)) }
reference.call('Runner', 'Runner.entitlements')
reference.call('Runner', 'Voiture.entitlements')

# Les widgets
%w[Manchette.swift PetitsWidgets.swift EditionWidget.swift PrivacyInfo.xcprivacy].each { |f| ajouter.call(widget, reference.call('UneWidget', f)) }
reference.call('UneWidget', 'UneWidget.entitlements')
palette = reference.call('Commun', 'Journal.swift')
ajouter.call(widget, palette)

# L'édition à écouter : Siri, raccourcis et bouton du widget
intention = reference.call('Commun', 'EcouterEdition.swift')
[runner, widget].each { |t| ajouter.call(t, intention) }

# Le menu Partager
partage = cible.call('PartagerLabo')
unless partage
  partage = project.new_target(:app_extension, 'PartagerLabo', :ios, '16.0', nil, :swift)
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
reference.call('PartagerLabo', 'Info.plist')
xcconfig = reference.call('PartagerLabo', 'PartagerLabo.xcconfig')
logique = %w[Nettoyeur.swift PhotoSansLieu.swift].map { |f| reference.call('PartagerLabo', f) }
ecrans = %w[PartagerController.swift PartagerView.swift].map { |f| reference.call('PartagerLabo', f) }
(logique + ecrans + [palette, reference.call('UneWidget', 'CrimsonText-SemiBold.ttf')]).each { |r| ajouter.call(partage, r) }

partage.build_configurations.each do |config|
  config.base_configuration_reference = xcconfig
  s = config.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'be.lebienheureux.lebienheureux.PartagerLabo'
  s['PRODUCT_NAME'] = '$(TARGET_NAME)'
  s['INFOPLIST_FILE'] = 'PartagerLabo/Info.plist'
  s['GENERATE_INFOPLIST_FILE'] = 'NO'
  s['SWIFT_VERSION'] = '5.0'
  s['IPHONEOS_DEPLOYMENT_TARGET'] = '16.0'
  s['TARGETED_DEVICE_FAMILY'] = '1,2'
  s['SKIP_INSTALL'] = 'YES'
  s['CODE_SIGN_STYLE'] = 'Automatic'
  s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks',
                                  '@executable_path/../../Frameworks']
end

# Les essais du Labo : le même code, les mêmes cas que l'app.
cas = groupe.call('RunnerTests').files.find { |f| f.path == '../../test/nettoyeur_cas.json' } ||
      groupe.call('RunnerTests').new_reference('../../test/nettoyeur_cas.json')
(logique + [cas, reference.call('RunnerTests', 'VoixTelephoneTests.swift')]).each { |r| ajouter.call(essais, r) }

# L'espace partagé entre l'app et ses widgets
{ runner => 'Runner/Runner.entitlements', widget => 'UneWidget/UneWidget.entitlements' }.each do |t, droits|
  t.build_configurations.each { |c| c.build_settings['CODE_SIGN_ENTITLEMENTS'] = droits }
end

# CarPlay s'essaie dans le simulateur sans l'accord d'Apple ; un vrai téléphone
# le refuserait tant que le compte n'y a pas droit.
runner.build_configurations.each do |c|
  c.build_settings['CODE_SIGN_ENTITLEMENTS[sdk=iphonesimulator*]'] = 'Runner/Voiture.entitlements'
end

# Siri compare ce qu'on lui dit aux phrases de la langue du projet.
project.root_object.development_region = 'fr'
project.root_object.known_regions = %w[fr en Base]

project.save
puts project.targets.map { |t| "#{t.name} : #{t.source_build_phase.files.map(&:display_name).join(', ')}" }
