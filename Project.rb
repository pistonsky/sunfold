require 'xcodeproj'
include Xcodeproj::Project::Object
p = Xcodeproj::Project.new('Sunfold.xcodeproj')
p.root_object.known_regions = %w[en ru Base]
pkg = p.new(XCLocalSwiftPackageReference)
pkg.relative_path = 'Packages/SolarClockKit'
p.root_object.package_references << pkg
config = p.main_group.new_file('Settings.xcconfig')
files = {}
phone,watch,widget,phone_widget = %w[Phone Watch Widget Widget].each_with_index.map do |folder,i|
  name = ['Sunfold','SunfoldWatch','SunfoldWidget','SunfoldPhoneWidget'][i]
  ios = i==0 || i==3
  t = p.new_target(i>=2 ? :app_extension : :application,name,ios ? :ios : :watchos,ios ? '17.0' : '10.0')
  t.frameworks_build_phase.files.to_a.each(&:remove_from_project)
  dep = p.new(XCSwiftPackageProductDependency)
  dep.package = pkg
  dep.product_name = 'SolarClockKit'
  t.package_product_dependencies << dep
  f = p.new(PBXBuildFile)
  f.product_ref = dep
  t.frameworks_build_phase.files << f
  (['Shared', folder] + (i>=2 ? [] : ['Apps'])).each do |dir|
    Dir["#{dir}/*"].sort.each do |path|
      ref = files[path] ||= p.main_group.new_file(path)
      if path.end_with?('.swift')
        t.source_build_phase.add_file_reference(ref)
      elsif path.end_with?('.xcassets','.xcstrings','.xcprivacy')
        t.resources_build_phase.add_file_reference(ref)
      end
    end
  end
  t.build_configurations.each do |c|
    c.base_configuration_reference = config
    b = c.build_settings
    b.update('SWIFT_VERSION'=>'5.0','GENERATE_INFOPLIST_FILE'=>'YES','INFOPLIST_FILE'=>"#{folder}/Info.plist",
      'PRODUCT_BUNDLE_IDENTIFIER'=>'$(SUNFOLD_ID)'+['','.watchkitapp','.watchkitapp.widget','.widget'][i],
      'TARGETED_DEVICE_FAMILY'=>ios ? '1' : '4','CURRENT_PROJECT_VERSION'=>'1','MARKETING_VERSION'=>'1.0',
      'SDKROOT'=>ios ? 'iphoneos' : 'watchos','SUPPORTED_PLATFORMS'=>ios ? 'iphoneos iphonesimulator' : 'watchos watchsimulator',
      'LD_RUNPATH_SEARCH_PATHS'=>'$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks')
    b['SWIFT_ACTIVE_COMPILATION_CONDITIONS']='DEBUG' if c.name=='Debug'
    b['SKIP_INSTALL']='YES' if i>0
    b['CODE_SIGN_ENTITLEMENTS']='Shared/Group.entitlements'
    b['REGISTER_APP_GROUPS']='YES'
    b['ASSETCATALOG_COMPILER_APPICON_NAME']='AppIcon' if i<2
    b['APPLICATION_EXTENSION_API_ONLY']='YES' if i>=2
  end
  scheme = Xcodeproj::XCScheme.new
  scheme.configure_with_targets(t,nil,launch_target:true)
  scheme.save_as(p.path,name,true)
  t
end
[[phone,phone_widget,'Embed App Extensions','13',''],[phone,watch,'Embed Watch Content','16','$(CONTENTS_FOLDER_PATH)/Watch'],[watch,widget,'Embed App Extensions','13','']].each do |host,child,name,type,path|
  host.add_dependency(child)
  phase = host.new_copy_files_build_phase(name)
  phase.dst_subfolder_spec = type
  phase.dst_path = path
  phase.add_file_reference(child.product_reference).settings={'ATTRIBUTES'=>['RemoveHeadersOnCopy']}
end
ui = p.new_target(:ui_test_bundle, 'SunfoldUITests', :ios, '17.0')
ui.add_dependency(phone)
ui.source_build_phase.add_file_reference(p.main_group.new_file('UITests/SunfoldUITests.swift'))
ui.build_configurations.each do |c|
  c.base_configuration_reference = config
  c.build_settings.update('PRODUCT_BUNDLE_IDENTIFIER'=>'$(SUNFOLD_ID).uitests',
    'TEST_TARGET_NAME'=>'Sunfold','SWIFT_VERSION'=>'5.0','TARGETED_DEVICE_FAMILY'=>'1',
    'GENERATE_INFOPLIST_FILE'=>'YES','SDKROOT'=>'iphoneos')
end
scheme = Xcodeproj::XCScheme.new
scheme.configure_with_targets(phone,ui,launch_target:true)
scheme.save_as(p.path,'Sunfold',true)
p.save
