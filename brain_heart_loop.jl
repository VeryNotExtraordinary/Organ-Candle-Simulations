using Random      # for the tests
using Statistics  # to allow use of built-in stats functions (mean, std)
using Printf      # for output formatting
                  """
using Plots       TO BE ADDED (eventually... )
                  """

mutable struct CandleTask  # ** the name 'Task' is already used by Julia --- changed name to 'CandleTask' to prevent shadowing
    name::String                 # name of the task
    computational_cost::Float64  # how thermodynamically taxing it is
    duration::Int                # how many steps it takes it complete
end

mutable struct CandleSystem
    #================ Resources ================#
    wax::Float64          # resource_n
    INITIAL_WAX::Float64  # resource_i

    #================ Brain State ================#
    brain_temp::Float64           # current brain temperature, temp_n
    BRAIN_CRITICAL_TEMP::Float64  # the temperature at which the brain overheats (fails)
    BRAIN_COOLING_RATE::Float64   # the rate at which the brain recovers

    #================ Heart State ================#
    heart_temp::Float64           # the current heart temperature, temp_n
    HEART_CRITICAL_TEMP::Float64  # the temperature ath which the heart overheats (fails)
    HEART_COOLING_RATE::Float64   #

    #================ Buffers (New Stuff!) ================# 
    stress_history::Vector{Float64}      # brain → heart (physical signal delay)
    heart_temp_history::Vector{Float64}  # heart → brain (interoception delay)
end

"""
Scarcity Multiplier:
    Heart works harder as wax depletes,
    Quadratic penalty to create critical threshold.
"""
function get_scarcity_multiplier(system::CandleSystem)
    depletion = 1.0 - (max(0.0, system.wax) / system.INITIAL_WAX)
    return 1.0 + (depletion^2 * 8.0)                               # increased to 8.0 for more obvious effect /
end                                                                # allow easier observation of what change occurs
                                                                   # within the 200 step limit.
                                                                   # in other words: ** chosen, not derived
"""
Brain decision including interoception delay:
    Brain checks Heart status with added lag.

effective_n:
    Step number used for prediction calculations.

actual_n:
    The step number we are actually on.
"""

function brain_decide_task(system::CandleSystem, task::CandleTask, lag::Int)
    # interoception
    perceived_heart_temp = 20.0  # if history is empty, brain defaults to 20.0

    if !isempty(system.heart_temp_history)  # otherwise,
                                            # get heart temperature from lag_n steps ago
        lookback             = min(lag, length(system.heart_temp_history) - 1)       # prevent looking into a history
        effective_n          = max(1, length(system.heart_temp_history) - lookback)  # that doesn't exist yet
        perceived_heart_temp = system.heart_temp_history[effective_n]
    end

    """
    ** NEW --- PANIC MODE: **
        If the Brain predicts the Heart is overheating, the Brain lowers its own threshold.

    Why add this now?
        New information:
            This is an independant mechanism, rather than a symptom of
            other distinct phisological events. 
        
            The Selfish Brain:
                The brain lowers the amount of resources spent on
                maintaining other organs under significant stress, 
                remaining majorly in-tact while the rest of the body
                deteriorates.  

    """

    heart_stress_ratio    = perceived_heart_temp / system.HEART_CRITICAL_TEMP
    effective_brain_limit = system.BRAIN_CRITICAL_TEMP

    if heart_stress_ratio > 0.85      # Heart at 85% of critical triggers the panic
        # significant stress -> Brain becomes very conservative / hoards resources 
        effective_brain_limit *= 0.4
    elseif heart_stress_ratio > 0.7   # Heart at 70% of critical -> Brain restricts resources slightly 
        effective_brain_limit *= 0.7
    end

    predicted_heat = system.brain_temp + task.computational_cost

    # decision based on effective brain limit
    if predicted_heat > effective_brain_limit
        # REFUSAL: Brain self-preservation 
        return false, 0.0, 0.0
    elseif predicted_heat > effective_brain_limit * 0.8
        # PARTIAL ACCEPT: compromise accuracy to reduce heat
        # ** FIXED: headroom now runs to 80% instead of the hard limit, and accuracy is capped at 1.0
        #    before, headroom / cost was always >= 1 in this branch, so a "partial" task made MORE heat than a full one
        headroom = (effective_brain_limit * 0.8) - system.brain_temp
        accuracy = clamp(headroom / task.computational_cost, 0.4, 1.0)
        scaled_cost = task.computational_cost * accuracy
        waste_heat = task.computational_cost * (1 - accuracy) * 0.3
        return true, accuracy, scaled_cost + waste_heat
    else
        # ACCEPT: resources are plentiful 
        return true, 1.0, task.computational_cost
    end
end

"""
Heart Logic: 
    Cannot make an autonomous decision to stop --- overheats if allocated resources are scarce.
"""
function update_heart!(system::CandleSystem, current_brain_stress::Float64, lag::Int)
    #================ 1. Update Stress History (Brain → Heart delay) ================#
    if length(system.stress_history) > 0
        popfirst!(system.stress_history)
        push!(system.stress_history, current_brain_stress)
    end

    #================ 2. Calculate Lagged Load ================#
    lag_load = length(system.stress_history) > 0 ? system.stress_history[1] : current_brain_stress

    #================ 3. Calculate Scarcity (forces heart to overwork) ================#
    scarcity = get_scarcity_multiplier(system)

    #================ 4. Heart Work Equation: Base + (Lagged Load × Scarcity) ================#
    # higher base work when heart is hot (positive feedback)
    heat_penalty = 1.0 + max(0.0, system.heart_temp - 40.0) / 30.0
    heart_work = (0.4 + (lag_load * 0.08)) * (scarcity * heat_penalty)

    #================ 5. Heart Physics (slow cooling → prone to overheat) ================#
    system.heart_temp += heart_work * 0.8                                          # work produces heat
    system.heart_temp -= (system.HEART_COOLING_RATE * (system.heart_temp - 20.0))  # heart temperature rate of change ...
    system.heart_temp = max(20.0, system.heart_temp)                               # ... kind of (this simulation uses widely-spaced discrete step sizes)

    #================ 6. Wax Consumption (** NEW: SCALED DOWN FOR 200-STEP SURVIVAL ** --- elongate the process to watch it take place) ================#
    # direct Brain use + Heart pumping overhead
    total_burn = current_brain_stress * 0.3 + heart_work * 0.15  # ** reduced scaling
    system.wax -= total_burn                                     # system net wax 

    return heart_work
end

function run_simulation(INITIAL_WAX::Float64, signal_lag::Int, num_steps::Int=200)
    # initialize buffers
    stress_hist = zeros(Float64, max(1, signal_lag + 1))
    heart_hist = fill(20.0, max(1, signal_lag + 1))       # start at ambient

    # relative tuning (each value reflects the organs' relationship to one another on one relative scale --- ** SIMULATION OF CONCEPT: the exact values were not derived.
    system = CandleSystem(
        INITIAL_WAX, INITIAL_WAX,
        20.0, 50.0, 0.2,          # Brain: cooling 0.2 (faster --- has thermal memory)
        20.0, 60.0, 0.1,          # Heart: cooling 0.1 (slower --- no self-awareness, prone to overheat)
        stress_hist, heart_hist
    )

    time_failure        = -1
    failure_reason      = "survived"
    max_heart_temp      = 20.0  # track maximum heart temperature reached
    max_heart_temp_step = 0     # track when max heart temp occurred (measured in steps)

    for step = 1:num_steps
        # update Heart temperature history (for interoception)
        push!(system.heart_temp_history, system.heart_temp)
        if length(system.heart_temp_history) > signal_lag + 1  # ** FIXED: adjusted for 1-based indexing 
            popfirst!(system.heart_temp_history)
        end

        # generate task (NEW: ** lower cost range for longer survival. previously, system would fail too quickly to observe)
        task_cost = rand(1.5:0.05:3.5)  # Reduced from 2.0-5.0
        task = CandleTask("Processing", task_cost, 1)

        # Brain decision including interoception
        (accept, _, active_cost) = brain_decide_task(system, task, signal_lag)  # var 'accept' will (eventually... ) be used to log accept / partial accept / reject  

        # Brain physics
        system.brain_temp += active_cost                                             # the consequence of accepting a task 
        system.brain_temp -= system.BRAIN_COOLING_RATE * (system.brain_temp - 20.0)  # minus the base cooling rate,
        system.brain_temp = max(20.0, system.brain_temp)                             # unless that would push the Brain's temp over the maximum temp. then the Brain's temp is the maximum temp

        # Heart update (potentially fatal)
        update_heart!(system, active_cost, signal_lag)

        # track maximum heart temperature
        # ** FIXED: moved here from the top of the loop, so the temperature that triggers an overheat gets recorded
        #    before, an overheating run ended before its final temperature was tracked, so the margin could never go negative
        if system.heart_temp > max_heart_temp
            max_heart_temp      = system.heart_temp  # heart cannot exceed maximum temperature
            max_heart_temp_step = step               # save when the overheating occured
        end

        # check failure conditions
        if system.wax <= 0
            time_failure = step
            failure_reason = "wax_depletion"
            break  # dead
        elseif system.heart_temp > system.HEART_CRITICAL_TEMP
            time_failure = step
            failure_reason = "heart_overheat"
            break  # also dead
        end
    end

    survival = time_failure == -1 ? num_steps : time_failure  # if survived report the steps taken, otherwise report up until the step of failure 

    # calculate Heart stress margin
    # positive = safe distance from critical, negative or 0 = exceeded critical
    heart_stress_margin = (system.HEART_CRITICAL_TEMP - max_heart_temp) / system.HEART_CRITICAL_TEMP

    # return everything in Tuple 
    return (survival, failure_reason, heart_stress_margin, max_heart_temp, max_heart_temp_step)
end

# ============================================ EXECUTE SIMULATION ============================================ #

println("Starting Simulation Sweep ...")

initial_waxes = 10:10:200  
signal_lags   = [0, 3, 5]  # test multiple lag severities (measured in steps) --- steps behind current step 
num_runs      = 25         # more runs for more statistics
rng_seed      = 1234       # ** NEW: fixed random seed so results are repeatable (on the same Julia version) --- change it for a different set of runs

Random.seed!(rng_seed)

#========== For the compiler (and the ability to run this simulation repeatedly in less time) ==========#
results        = Dict{Int, Tuple{Vector{Float64}, Vector{Float64}, Vector{String}}}()
failure_stats  = Dict{Tuple{Int, Int}, Dict{String, Int}}()        # (lag, wax) -> fail counts
survival_probs = Dict{Tuple{Int, Int}, Float64}()                  # (lag, wax) -> probability of reaching 200 (survival)
margin_stats   = Dict{Tuple{Int, Int}, Tuple{Float64, Float64}}()  # (lag, wax) -> (mean_margin,   std_margin)    # average and distribution
max_temp_stats = Dict{Tuple{Int, Int}, Tuple{Float64, Float64}}()  # (lag, wax) -> (mean_max_temp, std_max_temp)  # average and distribution 

for lag in signal_lags
    println("  Running Lag = $lag")
    survival_means   = Float64[]
    survival_stds    = Float64[]
    failure_reasons  = String[]

    for wax in initial_waxes
        batch_survivals     = Float64[]
        batch_margins       = Float64[]  # get heart stress margins
        batch_max_temps     = Float64[]  # get max heart temps
        wax_failure_reasons = Dict("wax_depletion" => 0, "heart_overheat" => 0, "survived" => 0)
        survived_count      = 0          # track runs that completed all 200 steps  

        for _ = 1:num_runs
            (survival, failure_reason, margin, max_temp, max_temp_step) = run_simulation(Float64(wax), lag)
            push!(batch_survivals, survival)
            push!(batch_margins, margin)
            push!(batch_max_temps, max_temp)
            wax_failure_reasons[failure_reason] += 1

            # check if run survived all 200
            if survival >= 200  # or survival == 200, since the simulation doesn't go beyond 
                survived_count += 1
            end
        end

        # calculate survival probability
        survival_probability       = survived_count / num_runs
        survival_probs[(lag, wax)] = survival_probability

        # calculate margin stats
        margin_mean              = mean(batch_margins)
        margin_std               = std(batch_margins)
        margin_stats[(lag, wax)] = (margin_mean, margin_std)

        # calculate max temperature stats
        max_temp_mean = mean(batch_max_temps)
        max_temp_std = std(batch_max_temps)
        max_temp_stats[(lag, wax)] = (max_temp_mean, max_temp_std)

        failure_stats[(lag, wax)] = wax_failure_reasons
        push!(survival_means, mean(batch_survivals))
        push!(survival_stds, std(batch_survivals))

        # determine most recurring reason for failure for this wax level
        dominant_cause = argmax([wax_failure_reasons["wax_depletion"],
                               wax_failure_reasons["heart_overheat"],
                               wax_failure_reasons["survived"]])
        causes         = ["wax", "heart", "survive"]
        push!(failure_reasons, causes[dominant_cause])
    end

    results[lag] = (survival_means, survival_stds, failure_reasons)
end

#================ OUTPUT HEART STRESS MARGIN RESULTS ================#
println("\n=============================== Heart Stress Margin Analysis ==============================")
println("(Positive = safe distance from critical, Negative = exceeded critical)")
println("Wax  | Lag0: Margin, (Mean ± Std) | Lag3: Margin, (Mean ± Std) | Lag5: Margin, (Mean ± Std)")
println("-----|----------------------------|----------------------------|---------------------------")

for wax = initial_waxes
    line = string(lpad(wax, 4))
    # output formatting 
    for lag in signal_lags
        margin_mean, margin_std = margin_stats[(lag, wax)]
        mean_formatted          = lpad(@sprintf("%+.3f  ", margin_mean), 15)  # show sign
        std_formatted           = lpad(@sprintf("  ±%.3f", margin_std), 11)
        line                   *= string(" | ", lpad(mean_formatted, 0), lpad(std_formatted, 6))
    end

    println(line)
end

#================ OUTPUT MAX HEART TEMPERATURE RESULTS ================#
println("\n================================ Maximum Heart Temperature Analysis =============================")
println("(Critical temperature = 60.0)")
println("Wax  | Lag0: Max Temp, (Mean ± Std) | Lag3: Max Temp, (Mean ± Std) | Lag5: Max Temp, (Mean ± Std)")
println("-----|------------------------------|------------------------------|-----------------------------")

for wax = initial_waxes
    line = string(lpad(wax, 4))

    for lag in signal_lags
        temp_mean, temp_std = max_temp_stats[(lag, wax)]
        mean_formatted      = lpad(@sprintf("%5.1f  ", temp_mean), 15)
        std_formatted       = lpad(@sprintf("  ±%4.1f", temp_std), 13)
        line               *= string(" | ", lpad(mean_formatted, 0), lpad(std_formatted, 6))
    end

    println(line)
end

#================ ADD NEW ANALYSES ================#
println("\n=== Heart Overheat Failure Probability ===")
println("(Runs that fail due to heart overheat (%))")
println("Wax   | Lag 0:  % | Lag 3:  % | Lag 5:  %")
println("------|-----------|-----------|----------")

for wax in initial_waxes
    line = string(lpad(wax, 5))
    for lag in signal_lags
        stats     = failure_stats[(lag, wax)]
        heart_pct = stats["heart_overheat"] / num_runs * 100
        line     *= string(" | ", lpad(round(heart_pct, digits=1), 8), "%")
    end
    println(line)
end

println("\n=== Wax Depletion Failure Probability ===")
println("Wax  | Lag 0:  % | Lag 3:  % | Lag 5:  %")
println("-----|-----------|-----------|-----------")

for wax in initial_waxes
    line = string(lpad(wax, 4))
    for lag in signal_lags
        stats   = failure_stats[(lag, wax)]
        wax_pct = stats["wax_depletion"] / num_runs * 100
        line   *= string(" | ", lpad(round(wax_pct, digits=1), 8), "%")
    end
    println(line)
end

println("\n= Heart Overheat as Fraction of Failures =")
println("(How many runs fail from heart overheat?)")
println("Wax   | Lag 0:  % | Lag 3:  % | Lag 5:  %")
println("------|-----------|-----------|-----------")

for wax in initial_waxes
    line = string(lpad(wax, 5))
    for lag in signal_lags
        stats    = failure_stats[(lag, wax)]
        failures = stats["wax_depletion"] + stats["heart_overheat"]
        if failures > 0
            heart_frac = stats["heart_overheat"] / failures * 100
        else
            heart_frac = 0.0  # no failures -> undefined, set to 0 instead
        end
        line *= string(" | ", lpad(round(heart_frac, digits=1), 8), "%")
    end
    println(line)
end

#================ VISUALIZE HEART STRESS MARGIN TRANSITION ================#
println("\n============= Heart Stress Margin Transition Visualization =============")
println("(█ = positive margin (safe), ▒ = near zero, ░ = negative margin (fatal))")
println("Wax | Lag0           | Lag3           | Lag5           ")
println("----|----------------|----------------|----------------")

for wax = initial_waxes
    line = string(lpad(wax, 4))

    for lag in signal_lags
        margin_mean, _ = margin_stats[(lag, wax)]

        # create visualization based on margin
        if margin_mean > 0.1
            # safe zone: positive margin > 10%
            bar = "██████████"
        elseif margin_mean > 0
            # buffer zone: positive but small margin (0-10%)
            bar_length = round(Int, margin_mean * 10)
            bar = "█"^bar_length * "▒"^(10 - bar_length)
        elseif margin_mean > -0.1
            # danger zone: negative but small margin (0 to -10%)
            bar_length = round(Int, abs(margin_mean) * 10)
            bar = "▒"^bar_length * "█"^(10 - bar_length)
        else
            # critical zone: negative margin > 10% --- wax depleted 
            bar = "░░░░░░░░░░"
        end

        # transition labels 
        if -0.05 <= margin_mean <= 0.05
            bar = bar * " (critical)"
        elseif margin_mean > 0
            bar = bar * " (safe)"
        else
            bar = bar * " (fatal)"
        end

        line   *= string(" | ", bar)
    end

    println(line)
end

#================ ANALYZE CRITICAL TRANSITION POINTS ================#
println("\n======================= Critical Transition Analysis ======================")
for lag in signal_lags
    println("\nLag = $lag:")

    # find wax amount where margin crosses from negative to positive
    prev_wax = 0
    prev_margin = 0.0

    for wax = initial_waxes
        margin_mean, _ = margin_stats[(lag, wax)]

        if ((prev_wax > 0) && (prev_margin <= 0) && (margin_mean > 0))
            println("  Margin transitions from negative to positive between wax=$prev_wax and wax=$wax")
            # interpolate to estimate transition point  
            if prev_margin != margin_mean
                transition_wax = (prev_wax + ((0 - prev_margin) * (wax - prev_wax)) / (margin_mean - prev_margin))
                println("  Estimated transition point: wax ≈ $(round(transition_wax, digits=1))")
            end
        end

        prev_wax    = wax
        prev_margin = margin_mean
    end

    # find wax with maximum variance in margin (critical slowing down)
    max_var_wax = 0
    max_var     = 0.0

    for wax in initial_waxes
        _, margin_std = margin_stats[(lag, wax)]
        if margin_std > max_var
            max_var     = margin_std
            max_var_wax = wax
        end
    end

    println("  Maximum margin variance at wax=$max_var_wax (std=$(round(max_var, digits=4)))")

    # find wax where mean margin is closest to zero
    closest_wax      = 0
    closest_distance = Inf

    for wax in initial_waxes
        margin_mean, _ = margin_stats[(lag, wax)]
        distance       = abs(margin_mean)
        if distance < closest_distance
            closest_distance = distance
            closest_wax      = wax
        end
    end

    println("  Margin closest to zero at wax=$closest_wax (margin=$(round(margin_stats[(lag, closest_wax)][1], digits=4)))")
end

#================ OUTPUT ORIGINAL TABLES (for comparison) ================#
println("\n" * "="^60)
println("Original Analysis Tables:")
println("="^60)

println("\n===================================== Simulation Results =====================================")
println("Wax  | Lag0: (Mean ± Std),  Mode | Lag3: (Mean ± Std),   Mode | Lag5: (Mean ± Std),   Mode")
println("-----|---------------------------|----------------------------|----------------------------")

for (i, wax) in enumerate(initial_waxes)
    line = string(lpad(wax, 4))

    for lag in signal_lags
        means, stds, modes = results[lag]
        mean_val           = round(means[i], digits=1)
        std_val            = round(stds[i], digits=1)
        mode               = modes[i]
        line              *= string(" | ", lpad(mean_val, 11), " ± ", lpad(std_val, 7), " [", mode, "]")
    end

    println(line)
end

println("\n=== Survival Probability Analysis ===")
println("Wax  | Lag 0: % | Lag 3: % | Lag 5: %")
println("-----|----------|----------|----------")

for wax = initial_waxes
    line = string(lpad(wax, 4))
    for lag in signal_lags
        prob = survival_probs[(lag, wax)]
        percentage = round(prob * 100, digits=1)
        line *= string(" | ", lpad(percentage, 7), "%")
    end
    println(line)
end

println("\n====================== Failure Type Probability Analysis =======================")
println("      (Runs that end in wax depletion / heart overheat / survival (in %))")
println("Wax  | Lag0:   (W/    H/   S) | Lag3:   (W/    H/   S) | Lag5:   (W/   H/    S)")
println("-----|------------------------|------------------------|-----------------------")

for wax = initial_waxes
    line = string(lpad(wax, 4))

    for lag in signal_lags
        stats = failure_stats[(lag, wax)]
        total = num_runs

        wax_pct = round(stats["wax_depletion"]/total * 100, digits=0)
        heart_pct = round(stats["heart_overheat"]/total * 100, digits=0)
        survive_pct = round(stats["survived"]/total * 100, digits=0)

        line *= string(" | ",
                      lpad(string(Int(wax_pct)), 10), "/",
                      lpad(string(Int(heart_pct)), 5), "/",
                      lpad(string(Int(survive_pct)), 5))
    end

    println(line)
end

println("\nSimulation Complete.")
