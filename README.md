# Organs as Candles

Simulating organ failure as candle-like thermodynamic decay, in Julia.

> **Status:** early and ongoing. This is a long-term project, and the models will keep changing. The simulations are conceptual: their parameters are chosen to make the dynamics visible, not derived from physiological data. This is exploratory research code, not a clinical or predictive tool.

## The idea

A candle is one of the simplest systems that keeps itself going by using itself up. Its flame holds a steady shape only while there is wax to burn. Burn it faster and it ends sooner; run it too hot and it fails before the wax is gone.

This project explores the hypothesis that organs, and the cascades in which they fail together, follow the same logic, because the same thermodynamics governs both:

- **Order costs fuel.** Living things are open systems: they keep their structure only by continuously spending energy, and that spending is irreversible, since usable energy ends up as heat that can't be recovered. Stability can be held or restored, but never for free.
- **Physiology is survival-first.** An organism can't escape that budget, but it can stretch it by predicting demand, rationing resources, and protecting the organs it can least afford to lose. A candle can't choose to burn more slowly. A brain can.

The simulations ask what happens when several of these "candles" share one supply of fuel, push on each other's workloads, and sense each other only through delayed signals. Which organ gives out first, and why? When does failure come from running out, and when from overheating? How do prediction and delay change the outcome?

## The candle model

Each organ is modeled as a candle:

| Candle | Organ model |
|---|---|
| Wax | A finite resource shared by every organ: burned, never replenished |
| Heat | The organ's temperature, a running measure of its workload. Work adds heat; rest lets it cool back toward ambient |
| Burning out | Failure when the shared resource runs out |
| Slumping in the heat | Failure when the organ passes its critical temperature |

What a candle lacks, and organs have, is **regulation**. In the Brain + Heart model, for example, the brain can sense danger and hold back, while the heart has to keep working unable to choose rest. Signals between organs arrive late, making every present decision a reaction to past events.

## Running

You need just need [Julia](https://julialang.org/downloads/) (simulations use standard libraries).

## Assumptions and limitations

- **Values are chosen, not derived.** They're tuned relative to each other so the dynamics play out within 200 steps.
- **"Temperature" is abstract.** It stands for an organ's accumulated workload, not literal tissue temperature.
- **Fuel is a lifetime budget.** Wax is never replenished: nothing eats, and spent resources never come back.
- **Time steps are coarse.** Updates are discrete and widely spaced, so the cooling rule only approximates a continuous rate.
- **Organs are reduced to a few behaviors.** For instance, the brain protects itself by refusing work, and only fails when another organ fails. 
- **Nothing is validated against data (yet).** The goal is qualitative behavior: which failure mode dominates, where transitions happen, and how lag affects the result. 

## Looking forward

- More organs and different failure cascades
- Plots of the results (Plots.jl)
- Logging each brain decision (accept, partial, refuse)

## Related ideas

Established work on the same questions. The selfish brain and critical-transition ideas feed directly into the code; the rest aren't sources the model was built from, but they're useful context and a good starting point for evaluating the hypothesis.

**Thermodynamics and aging**

- Schrödinger, E. (1944). *What Is Life?* Cambridge University Press. Organisms keep their internal order by feeding on "negative entropy" from their surroundings: the thermodynamic starting point for this project.
- Pearl, R. (1928). *The Rate of Living.* The original "organisms as candles": the faster a creature spends its energy, the shorter it lives. It hasn't held up well against comparative data, since bats and many birds burn energy fast yet live long. This project differs by focusing on regulation, delays, and interactions between organs.
- Kirkwood, T. B. L. (1977). Evolution of ageing. *Nature*, 270, 301–304. The disposable soma theory: energy spent on maintenance and repair can't go to reproduction, so evolution favors spending less on upkeep than indefinite survival would need, and bodies age. The closest established relative of this project's resource-allocation idea.
- Gavrilov, L. A., & Gavrilova, N. S. (2001). The reliability theory of aging and longevity. *Journal of Theoretical Biology*, 213(4), 527–545. Applies reliability engineering to aging: when a system's backup parts can't be replaced, its failure rate climbs over time even if each part's own risk stays constant.

**Prediction and preservation**

- Sterling, P. (2012). Allostasis: a model of predictive regulation. *Physiology & Behavior*, 106(1), 5–15. Argues that the body regulates by forecasting, adjusting ahead of demand rather than only correcting errors after the fact: the "prediction" half of prediction and preservation.
- Peters, A., et al. (2004). The selfish brain: competition for energy resources. *Neuroscience & Biobehavioral Reviews*, 28(2), 143–180. Proposes that the brain puts its own energy supply first, pulling resources from the rest of the body when it runs short. The inspiration for the brain's panic mode.

**Coupled organs and tipping points**

- Bashan, A., et al. (2012). Network physiology reveals relations between network topology and physiological function. *Nature Communications*, 3, 702. Models the body as a network of constantly interacting organ systems, so trouble in one can spread to the rest.
- Scheffer, M., et al. (2009). Early-warning signals for critical transitions. *Nature*, 461, 53–59. Systems nearing a tipping point recover from small disturbances more slowly, which shows up as rising variance ("critical slowing down"). The idea behind the variance check in the Critical Transition Analysis.

## Feedback

This project comes from a physics background rather than biological one. If you work in physiology, medicine, or aging research and something here looks incorrect, please open an issue. Corrections are welcome and appreciated—not just to improve project accuracy, but to point the future of the hypothesis in a more meaningful direction. 

---
---
---

### Final note

I'm always learning, improving, and refining, making it highly likely this project and document will see significant information and conceptual changes in the future. 
Come back and check it from time to time (: 
