This is the short version of how we make Fasol Doctor recognise crop diseases from a photograph. No technical knowledge needed. The detailed guide sits behind this one for whoever does the actual work.

**For the hackathon we will use only free photographs that already exist online.** No field trips, no collection team. Section 8 covers what we would add later to make it properly good.

## **The one idea behind all of it**

We are not building an AI from nothing. We are taking one that already exists and teaching it about rice.

Think of it like hiring a doctor who trained abroad. She already knows how to look at things, spot patterns, tell healthy tissue from damaged tissue. She has never seen Bangladeshi rice. So we sit her down with a few thousand labelled photographs, and within days she knows our diseases.

That is genuinely what happens. Somebody else already spent millions of images teaching the model to see. We only teach it the last part.

**This is why we do not need a research lab.** We need photographs, and those already exist.

## **What the finished thing does**

You give it one photo. It gives back a short list.

photo of a rice leaf   →   Bacterial Leaf Blight     81%  
                           Brown Spot                12%  
                           Tungro                     4%  
                           Healthy                    2%  
                           Not a rice leaf            1%

That is all the AI does. The treatment plan, the officer directory, the outbreak alerts, the incidence count — all of that is normal app development sitting on top of this one list.

## **The photographs already exist, and one set is very good**

Researchers in Bangladesh have already done the field work and published it free.

The important one is **RiceLeafBD**: 1,555 photographs taken in real fields in Sylhet and Dhaka, on ordinary phones — a Samsung Galaxy S21 Ultra and a Redmi Note 9 — across cloudy, sunny and windy days, with every label checked by agricultural experts.

Read that again: real fields, real phones, mixed weather, expert-verified. That is exactly the dataset our own collection trip would have produced. Someone already made the trip and gave it away.

| What we download | How many | What it gives us |
| ----- | ----- | ----- |
| **RiceLeafBD** (Sylhet & Dhaka, real fields, phone cameras) | 1,555 | Our most valuable set. This is what farmers' photos actually look like. |
| **Sethy rice leaf dataset** | 5,932 | Bulk teaching material — clean photos, four diseases |
| **RiceyLeafDisease** (Sirajganj & Pabna) | 1,701 | More regions, more lighting variety |
| **BRRI dataset** | 2,753 | Bangladesh Rice Research Institute, expert-annotated |

Around ten thousand photographs, free, downloadable this week.

## **The four diseases we will cover**

`Bacterial Leaf Blight` · `Brown Spot` · `Tungro` · `Healthy` · plus `Not a rice leaf`

**We are deliberately leaving out leaf blast for now.** Our best field dataset does not include it. Matching our disease list to our best data is worth more than claiming an extra disease we cannot test properly. We list it as a known gap in the roadmap, which is a much better look than quietly getting it wrong.

## **The one thing we do shoot ourselves — one afternoon**

We need a folder of photographs that are **not** rice leaves.

Here is why. If we only teach the model four diseases, then when a farmer photographs his hand, a goat, or his shoe, it will confidently answer "brown spot". It has no way to say *I don't know*.

So we need about 200 photos of anything that isn't a rice leaf: hands, soil, sky, pavement, other plants, blurry nothing, a few indoor shots. Walk around the office and the neighbourhood for an afternoon. That is the entire task.

**This little folder is what makes the "ask a person" feature work.** Without it, the escalation path in the app has nothing to trigger it.

## **The steps, and how long**

| Step | What happens | How long |
| ----- | ----- | ----- |
| **1\. Prove it works** | Free Google website called Teachable Machine. Drag in downloaded photos, press one button, working demo. No code at all. | Half a day |
| **2\. Download and tidy** | Get the four datasets. Remove duplicates. Sort into folders. This is most of the actual work. | 2 days |
| **3\. Shoot the "not rice" folder** | One afternoon around Dhaka. | Half a day |
| **4\. Train** | Someone technical runs a script twice — once on the bulk photos, once on the field photos. Each run takes under an hour on a free Google/Kaggle computer or on Mohabbat's PC. | 2 days |
| **5\. Read the numbers and export** | Check what it is good and bad at. Hand one file to the app developer. | 1 day |

**Total: about one week.** The training itself is minutes. Nearly all the time goes on downloading, deduplicating and sorting.

## **Where the computer comes from**

**Free, and enough for us.** Kaggle gives every verified account about 30 hours of GPU time a week at no cost, no credit card. Our whole job takes under an hour. Google Colab is the backup.

**Mohabbat's PC as well.** The RTX 5070 trains faster and has no time limits. It needs a specific software setup because the card is very new — the detailed guide covers it, and there is a script that checks the setup in five seconds before anyone wastes an hour.

**We will not pay for anything.** No cloud bills, no subscriptions, no paid datasets.

## **What good looks like — and the slide that wins the room**

Published papers on rice disease claim 95–99% accuracy. **We should not promise that, and we should not believe it.** Those numbers come from clean photographs: one leaf, plain background, good light, taken by a researcher. Put those same models in front of real field photos and measured accuracy has dropped by 20 to 50 percentage points, and in one study by 67\.

So we will report **two** numbers instead of one:

| Number | What it means | Rough expectation |
| ----- | ----- | ----- |
| **Trained on clean photos, tested on field photos** | What happens if you do what most teams do | Much lower — possibly 40–70% |
| **After adapting to field photos** | What happens when you do it properly | Our real result |

That first number is our best slide. It shows the problem exists, on our own data. The second shows we fixed it.

Every other team will present one number near 99% from a clean public dataset. We will present the failure and the fix. Anyone in the room who knows this field will spot the difference immediately.

Alongside the accuracy figure, two things matter just as much:

* **The right answer is in the top three almost every time**, so a short ranked list is genuinely useful even when the top answer is wrong  
* **When the model is unsure, it says so**, and the case goes to a field worker

*These are estimates, not promises. We measure and report whatever we actually get.*

## **Later, to make it properly good — the field work**

Everything above gets us a credible, honestly-measured model in a week. It does not get us a product. This is what field collection adds, and it is worth being clear about it because it is the difference between a demo and something a farmer relies on.

### **What field photographs would give us**

| What we add | Why it matters |
| ----- | ----- |
| **Photos from our actual pilot districts** | The free dataset covers Sylhet, Dhaka, Sirajganj and Pabna. If we pilot somewhere else, the model has never seen that place. |
| **Photos across both growing seasons** | The free set was shot in Amon season. Boro rice in February looks different. Right now we cover half the year. |
| **Photos on cheap phones** | The good dataset used a flagship Samsung and a mid-range Redmi. Our farmers will use less. |
| **Early-stage symptoms** | This is the big one. Public datasets show clear, developed disease. A farmer benefits most when it is barely visible — and that is exactly where a field study of a comparable app found farmers losing trust, because it could not distinguish early signs on young rice. |
| **Leaf blast and more diseases** | So we can stop leaving diseases out. |
| **Multiple photos of the same plant** | Needed for the multi-image engine to work for real. Public datasets are single leaves only. |
| **Photos of the same plant over time** | Lets us tell "getting worse" from "getting better", which the follow-up feature needs. |
| **Wrong and useless photos** | Real farmers' blurry, dark, wrong-subject attempts. We need these to train the capture-guidance flow. |

### **What that would take**

* **About 200 photographs per disease** from the pilot districts, so roughly 1,000  
* **Four shots per plant** — leaf close-up, lesion macro, whole plant, wide view  
* **An agronomist confirming every label.** Not optional. A photo in the wrong folder teaches the model to be wrong, and no amount of retraining fixes it later.  
* **Deliberately mixed conditions** — cloudy, bright, morning, midday, shaky, different phone models. If every training photo is perfect, the app only works on perfect photos, and farmers do not take perfect photos.  
* **No people, no faces, no house numbers.** Plants only. Ask the farmer's permission and record that you asked.  
* **Roughly 3 to 6 weeks**, mostly field workers with phones rather than anyone at a computer.

### **A middle option worth trying first**

BRAC already has community agriculture workers in the field right now. A WhatsApp group and a one-page instruction card could bring in 50 to 100 photographs from a real pilot district within a week, with nobody making a trip.

Even 50 photos from our actual target district would meaningfully strengthen the test set. Worth asking before we assume field data is out of reach.

This is Phase 0 of the real product, exactly where the BRD already puts it. The hackathon result is the evidence that justifies funding it.

## **Three things that can quietly ruin it**

**1\. Cheating by accident.** Several of the free datasets contain copies of each other. If the same photograph ends up in both the "learn from this" pile and the "test on this" pile, our score looks fantastic and means nothing. The technical person must remove duplicates before starting. It is one command, and skipping it is the most common mistake in this entire field.

**2\. Testing on the wrong photos.** We must judge the model only on the real field photographs, never on the clean downloaded ones. Otherwise we will be confident about something that fails on day one.

**3\. Quoting the wrong number.** If anyone tells BRAC to expect 99%, the project looks like a failure when it is actually going well. Everyone on the team should know the honest figure and where it came from.

## **Who does what**

| Person | Job |
| ----- | ----- |
| **Designer** | Step 1 demo. Shoot the "not rice" folder. Decide how confidence and uncertainty appear in the app. Write the capture-guidance flow. |
| **Technical person** | Download, deduplicate, split, run the two scripts, read the numbers, export the file. |
| **Agronomist** *(if available)* | Spot-check a sample of the downloaded labels. The datasets are already expert-verified, so this is a sanity check now — but it becomes essential the moment we collect our own. |
| **App developer** | Put the exported file into the Android app. |

**Note:** nobody on this list is a machine learning researcher. That is on purpose. Nothing here requires inventing anything new.

## **The short version of the short version**

We download about ten thousand free rice disease photographs — including 1,555 taken in real Bangladeshi fields on ordinary phones — spend an afternoon shooting 200 photos of things that are not rice leaves, and use free computers to teach an existing AI model to recognise four diseases. About one week, no field trips, no cost.

We report an honest accuracy figure on real field photos rather than a flattering one from a clean dataset, and we build the app so that when the model is unsure, a real person picks up the case.

Then, when the pilot is funded, we go to the fields and make it properly good.

