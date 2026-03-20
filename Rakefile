# frozen_string_literal: true

require "bundler/gem_tasks"
require "rake/testtask"

Rake::TestTask.new(:test) do |task|
  task.libs << "lib"
  task.libs << "test"
  task.pattern = "test/test_*.rb"
  task.warning = true
end

desc "Generate RBS files from inline annotations"
task :"sig:generate" do
  sh "rbs-inline", "--opt-out", "--output", "sig/generated", "lib"
end

begin
  require "steep/rake_task"

  Steep::RakeTask.new(:steep)
rescue LoadError
  nil
end

task default: :test
