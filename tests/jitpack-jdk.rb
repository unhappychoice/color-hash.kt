require 'yaml'

root = File.expand_path('..', __dir__)
workflow = YAML.safe_load_file(File.join(root, '.github/workflows/ci.yml'))
steps = workflow.fetch('jobs').fetch('test').fetch('steps')
java_setup = steps.find { |step| step.fetch('uses', '').start_with?('actions/setup-java@') }
ci_java = java_setup.fetch('with').fetch('java-version').to_s

jitpack = YAML.safe_load_file(File.join(root, 'jitpack.yml'))
commands = jitpack.fetch('before_install')
install_java = /\Asdk install java (#{Regexp.escape(ci_java)}\.[\w.+-]+-tem)\z/
installed_java = commands.filter_map { |command| install_java.match(command)&.[](1) }.first
selected_java = commands.index("sdk use java #{installed_java}")

abort 'Expected JitPack to install and select the same Temurin major as CI' unless
  installed_java && selected_java && commands.index("sdk install java #{installed_java}") < selected_java
