require 'yaml'

SENSOR = 'cicd-sensor/cicd-sensor-action'
PIN = '2bc31a18949a77cd5f5bd452f24f00fbb507cdf6'
LINUX_ONLY = "runner.os == 'Linux'"

def mode(job)
  return nil if job['uses'] || job['container']

  labels = Array(job['runs-on'])
  return nil if labels.any? { |label| %w[self-hosted ubuntu-slim].include?(label) }
  return :linux if labels.any? { |label| label.is_a?(String) && label.match?(/\Aubuntu-(?:latest|\d+\.\d+(?:-arm)?)\z/) }
  return :conditional if labels.any? { |label| label.is_a?(String) && label.start_with?('${{') }

  nil
end

def covers?(step, mode)
  return false unless step && step['uses'].to_s.start_with?("#{SENSOR}@")
  return false if step['continue-on-error'] && step['continue-on-error'] != false

  condition = step['if'].to_s.strip.sub(/\A\$\{\{\s*(.*?)\s*\}\}\z/, '\1')
  condition.empty? || condition == 'true' || (mode == :conditional && condition == LINUX_ONLY)
end

def yaml_node(mapping, key)
  mapping.children.each_slice(2).find { |field, _| field.respond_to?(:value) && field.value == key }&.last
end

def inspect_workflow(path, source, command)
  parsed = YAML.safe_load(source, aliases: true) || {}
  jobs = parsed.fetch('jobs', {})
  targets = jobs.map do |name, job|
    runner = mode(job)
    next if runner.nil? || covers?(Array(job['steps']).first, runner)

    [name, runner]
  end.compact
  return [] if targets.empty?
  return targets.map { |name, _| "#{path}: #{name} must start cicd-sensor" } if command == 'check'

  lines = source.lines
  job_nodes = yaml_node(YAML.parse(source).root, 'jobs')
  insertions = targets.map do |name, runner|
    steps = yaml_node(yaml_node(job_nodes, name), 'steps')
    first = steps.is_a?(Psych::Nodes::Sequence) && steps.children.first
    line = first && first.start_line
    indent = line && lines[line][/\A\s*(?=- )/]
    if indent.nil? || jobs[name].fetch('steps').any? { |step| step['uses'].to_s.start_with?("#{SENSOR}@") }
      raise "#{path}: #{name} requires a manual sensor migration"
    end

    sensor = if runner == :conditional
               ["- if: #{LINUX_ONLY}", "  uses: #{SENSOR}@#{PIN} # v0.0.41"]
             else
               ["- uses: #{SENSOR}@#{PIN} # v0.0.41"]
             end
    sensor += ['  with:', "    enable-html-report: 'false'", "    enable-attestation-artifact: 'false'"]
    [line, sensor.map { |text| "#{indent}#{text}\n" }]
  end
  insertions.sort_by(&:first).reverse_each { |line, sensor| lines.insert(line, *sensor) }
  result = lines.join
  raise "#{path}: generated workflow failed the sensor check" unless inspect_workflow(path, result, 'check').empty?

  File.write(path, result)
  []
end

command = ARGV.shift
abort('Usage: sensor_policy.rb check|render [WORKFLOW ...]') unless %w[check render].include?(command)
findings = ARGV.select { |path| path.end_with?('.yml', '.yaml') }.flat_map do |path|
  inspect_workflow(path, File.read(path), command)
end
abort(findings.join("\n")) unless findings.empty?
