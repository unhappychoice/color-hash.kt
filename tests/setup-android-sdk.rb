require 'fileutils'
require 'open3'
require 'tmpdir'

def check_sdk_setup(project, platform, build_tools)
  sdk_setup_command = 'sh scripts/setup-android-sdk.sh'
  sdk = File.join(project, 'sdk')
  sdkmanager = File.join(sdk, 'cmdline-tools/latest/bin/sdkmanager')
  FileUtils.mkdir_p(File.dirname(sdkmanager))
  File.write(sdkmanager, "#!/bin/sh\nprintf '%s\\n' \"$@\"\n")
  File.chmod(0o755, sdkmanager)
  env = { 'ANDROID_HOME' => sdk }

  output, status = Open3.capture2(env, sdk_setup_command, chdir: project)
  abort 'Expected SDK setup to install the declared platform and Build-Tools' unless
    status.success? && output == "platforms;#{platform}\nbuild-tools;#{build_tools}\n"

  android_jar = File.join(sdk, 'platforms', platform, 'android.jar')
  aapt2 = File.join(sdk, 'build-tools', build_tools, 'aapt2')
  [android_jar, aapt2].each do |file|
    FileUtils.mkdir_p(File.dirname(file))
    FileUtils.touch(file)
  end
  File.chmod(0o755, aapt2)
  output, status = Open3.capture2(env, sdk_setup_command, chdir: project)
  abort 'Expected SDK setup to reuse the installed platform and Build-Tools' unless status.success? && output.empty?
end

root = File.expand_path('..', __dir__)
sdk_requirements = File.readlines(File.join(root, 'gradle/android-sdk.properties'), chomp: true)
                       .reject { |line| line.empty? || line.start_with?('#') }
                       .to_h { |line| line.split('=', 2) }
platform = "android-#{sdk_requirements.fetch('android_compile_sdk')}"
build_tools = sdk_requirements.fetch('android_build_tools')

["\n", "\r\n"].each do |newline|
  Dir.mktmpdir('.android-sdk-test.', root) do |project|
    FileUtils.cp_r(File.join(root, 'scripts'), project)
    FileUtils.mkdir_p(File.join(project, 'gradle'))
    properties = sdk_requirements.map { |key, value| "#{key}=#{value}#{newline}" }.join
    File.write(File.join(project, 'gradle/android-sdk.properties'), properties)
    check_sdk_setup(project, platform, build_tools)
  end
end
