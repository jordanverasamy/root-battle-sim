#!/usr/bin/env ruby

require 'optparse'

class BattleSimulator
  def initialize(attackers, defenders, max_battles, sample_size)
    @initial_attackers = attackers
    @initial_defenders = defenders
    @max_battles = max_battles
    @sample_size = sample_size
  end

  def roll_dice
    [rand(4), rand(4)]
  end

  def battle(attackers, defenders)
    die1, die2 = roll_dice
    attacker_roll = [die1, die2].max
    defender_roll = [die1, die2].min
    
    attacker_damage = [attacker_roll, attackers].min
    defender_damage = [defender_roll, defenders].min
    
    new_attackers = [attackers - defender_damage, 0].max
    new_defenders = [defenders - attacker_damage, 0].max
    
    [new_attackers, new_defenders]
  end

  def run_single_simulation
    attackers = @initial_attackers
    defenders = @initial_defenders
    battles_fought = 0

    while battles_fought < @max_battles && attackers > 0 && defenders > 0
      attackers, defenders = battle(attackers, defenders)
      battles_fought += 1
    end

    if attackers > 0 && defenders == 0
      { result: :win, battles: battles_fought, final_attackers: attackers, final_defenders: defenders }
    elsif attackers == 0 && defenders > 0
      { result: :loss, battles: battles_fought, final_attackers: attackers, final_defenders: defenders }
    else
      { result: :stalemate, battles: battles_fought, final_attackers: attackers, final_defenders: defenders }
    end
  end

  def run
    results = []
    
    @sample_size.times do
      results << run_single_simulation
    end
    
    analyze_results(results)
  end

  def analyze_results(results)
    wins = results.count { |r| r[:result] == :win }
    losses = results.count { |r| r[:result] == :loss }
    stalemates = results.count { |r| r[:result] == :stalemate }
    
    total = results.length
    win_pct = (wins.to_f / total * 100).round(1)
    loss_pct = (losses.to_f / total * 100).round(1)
    stalemate_pct = (stalemates.to_f / total * 100).round(1)
    
    avg_battles = (results.sum { |r| r[:battles] }.to_f / total).round(1)
    
    puts "\n=== Root Battle Simulation Results ==="
    puts "Initial setup: #{@initial_attackers} attackers vs #{@initial_defenders} defenders"
    puts "Max battles per simulation: #{@max_battles}"
    puts "Sample size: #{@sample_size}"
    puts
    puts "Results:"
    puts "  Win:       #{wins.to_s.rjust(4)} / #{total} (#{win_pct}%)"
    puts "  Loss:      #{losses.to_s.rjust(4)} / #{total} (#{loss_pct}%)"
    puts "  Stalemate: #{stalemates.to_s.rjust(4)} / #{total} (#{stalemate_pct}%)"
    puts
    puts "Average battles per simulation: #{avg_battles}"
    
    if wins > 0
      win_results = results.select { |r| r[:result] == :win }
      avg_final_attackers = (win_results.sum { |r| r[:final_attackers] }.to_f / wins).round(1)
      puts "Average attackers remaining in wins: #{avg_final_attackers}"
    end
    
    if losses > 0
      loss_results = results.select { |r| r[:result] == :loss }
      avg_final_defenders = (loss_results.sum { |r| r[:final_defenders] }.to_f / losses).round(1)
      puts "Average defenders remaining in losses: #{avg_final_defenders}"
    end
    
    results
  end

  def generate_graph(results)
    attacker_counts = Hash.new(0)
    defender_counts = Hash.new(0)
    
    results.each do |r|
      attacker_counts[r[:final_attackers]] += 1
      defender_counts[r[:final_defenders]] += 1
    end
    
    total = results.length.to_f
    
    max_attackers = [@initial_attackers, attacker_counts.keys.max].max
    max_defenders = [@initial_defenders, defender_counts.keys.max].max
    
    File.open("battle_data.dat", "w") do |f|
      f.puts "# Warriors Attacker_Probability Defender_Probability"
      (0..[max_attackers, max_defenders].max).each do |count|
        attacker_prob = attacker_counts[count] / total
        defender_prob = defender_counts[count] / total
        f.puts "#{count} #{attacker_prob} #{defender_prob}"
      end
    end
    
    gnuplot_script = <<~SCRIPT
      set terminal png size 800,600
      set output 'battle_distribution.png'
      set title 'Final Warrior Distribution (#{@initial_attackers}v#{@initial_defenders}, max #{@max_battles} battles, n=#{@sample_size})'
      set xlabel 'Number of Warriors Remaining'
      set ylabel 'Probability'
      set grid
      set key top right
      plot 'battle_data.dat' using 1:2 with lines linewidth 2 linecolor rgb 'red' title 'Attackers', \\
           'battle_data.dat' using 1:3 with lines linewidth 2 linecolor rgb 'blue' title 'Defenders'
    SCRIPT
    
    File.open("battle_plot.gp", "w") { |f| f.puts gnuplot_script }
    
    system("gnuplot battle_plot.gp")
    
    if File.exist?("battle_distribution.png")
      puts "\nGraph generated: battle_distribution.png"
      system("open battle_distribution.png")
    else
      puts "\nWarning: Could not generate graph. Make sure gnuplot is installed."
    end
    
    File.delete("battle_data.dat") if File.exist?("battle_data.dat")
    File.delete("battle_plot.gp") if File.exist?("battle_plot.gp")
  end
end

options = {}
OptionParser.new do |opts|
  opts.banner = "Usage: ruby battle.rb [options]"

  opts.on("--attackers=N", Integer, "Number of attacking warriors") do |n|
    options[:attackers] = n
  end

  opts.on("--defenders=N", Integer, "Number of defending warriors") do |n|
    options[:defenders] = n
  end

  opts.on("--battles=N", Integer, "Maximum number of battles per simulation") do |n|
    options[:battles] = n
  end

  opts.on("--sample-size=N", Integer, "Number of simulations to run") do |n|
    options[:sample_size] = n
  end

  opts.on("--graph", "Generate probability distribution graph") do
    options[:graph] = true
  end

  opts.on("-h", "--help", "Show this message") do
    puts opts
    exit
  end
end.parse!

required_options = [:attackers, :defenders, :battles, :sample_size]
missing_options = required_options - options.keys

unless missing_options.empty?
  puts "Missing required options: #{missing_options.join(', ')}"
  puts "Use --help for usage information"
  exit 1
end

simulator = BattleSimulator.new(
  options[:attackers],
  options[:defenders],
  options[:battles],
  options[:sample_size]
)

results = simulator.run

if options[:graph]
  simulator.generate_graph(results)
end