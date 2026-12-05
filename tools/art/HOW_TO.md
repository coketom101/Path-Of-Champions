# Making card art with a free AI tool

The game draws every card in code. Any picture you add replaces the drawn art for that one card, relic, power, card item or adventure. Everything else keeps the drawn art, so you can add pictures a few at a time.

## 1. Install the free tool (once)

- **ComfyUI Desktop** is free, runs offline on your own PC and has a Windows installer: https://www.comfy.org/download
- It needs an NVIDIA graphics card. Check which model fits yours:
  - **FLUX.1 schnell** (best pictures, free for any use under the Apache 2.0 licence): about 12 GB of graphics memory is comfortable, and 8 GB can work. Download `flux1-schnell-fp8.safetensors` from https://huggingface.co/Comfy-Org/flux1-schnell and put it in `ComfyUI/models/checkpoints`.
  - **SDXL base 1.0** (for 6-8 GB cards; its licence allows game use, with a short list of banned uses): download `sd_xl_base_1.0.safetensors` from https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0 into the same folder.
- Avoid "FLUX.1 dev". It is not free for commercial use.

## 2. Make the pictures

**Automatically (recommended).** Open ComfyUI and leave it running. Then, in the game's project folder, run:

```
python tools/art/generate_art.py --only cards --limit 5     (try five first)
python tools/art/generate_art.py                            (everything, FLUX.1 schnell)
python tools/art/generate_art.py --model sdxl               (everything, SDXL)
```

This needs Python 3 from https://www.python.org. The script saves each picture in the right place (`art/cards/...`) under the right name, and skips pictures that already exist, so you can stop it and run it again. To get a new take on a picture you don't like: `python tools/art/generate_art.py --redo base:veyra --seed 7`.

**By hand.** Open `art_list.csv` in Excel. Each row has the prompt to paste, the size and the file name. Save the picture under that name in the game's `art` folder.

## Or: use OpenAI's image API (paid)

If you'd rather not install anything, the same script can use OpenAI's image API instead of ComfyUI. The pictures come back as JPEGs and are saved in the same places.

- **It costs money per picture.** A ChatGPT Plus subscription does not include API use: the API is billed separately at https://platform.openai.com (Settings > Billing). Set a monthly limit there before a big run.
- Make a key at https://platform.openai.com/api-keys. Never put the key in a file in this project or paste it into a chat.
- Windows: run `setx OPENAI_API_KEY "sk-..."` once, then open a new terminal.

```
python tools/art/generate_art.py --backend openai --sample 10          (ten varied pictures to judge the look)
python tools/art/generate_art.py --backend openai --only relics        (one kind)
python tools/art/generate_art.py --backend openai --quality high       (everything still missing; high costs more)
python tools/art/generate_art.py --backend openai --sample 10 --dry-run   (list what it would make, spend nothing)
```

- The default model is `gpt-image-2.6-flare`; `--openai-model gpt-image-2.6-sunburst` picks the other current one.
- A refused key or an empty account stops the run at once, so you are never charged for a run of failures. Busy answers are retried with growing waits.
- Pictures you already have (in any format) are skipped, the same as with ComfyUI. `--redo <id>` replaces one.

### Big runs: openai_batch.py (parallel, with a spending cap)
- `python tools/art/openai_batch.py --csv tools/art/art_list/art_list.csv --out <folder> --ids-file ids.txt --quality medium --cap 30`
  makes six pictures side by side, writes `<folder>/<kind>/<id>.jpg` and adds one line per picture (with its real cost from
  the API's token count) to a ledger. It stops before the ledger total passes `--cap` dollars and skips pictures the ledger
  already has (`--redo` to remake them, `--dry-run` to see what would be made).
- Measured prices (gpt-image-2.6-flare, Dec 2026): card 896x1152 high about $0.042, medium $0.035; square 1024 medium
  $0.044, low $0.025.
- Themed sets: the Worlds Beyond pack and boss loot take their prompts from `tools/art/themed_looks/*.json` (a look per
  champion form, a subject per card and relic, the set's theme and style) and star power emblems from
  `tools/art/themed_star_motifs.json`. Add a row there for every new card in those sets.
- Then shrink into the game with `python tools/art/shrink_art.py <folder> --ids a,b --redo`.

## 3. See it in the game

Go to Settings > Art > **Reload art** (or restart the game). Settings > Art also shows how many pictures were found and opens the folder.

- **Folder:** `art/` in the project folder. In an exported build, use an `art` folder next to the .exe.
- **File names:** the id with `:` written as `--`, for example `art/cards/base--veyra.png`. PNG, JPG and WEBP all work, at any size. Card pictures are cropped to the card's art window, so keep the subject in the upper part of the picture.

## Notes

- The list has 461 pictures (expansion batch 2): 245 cards (champion forms included), 66 relics, 107 powers, 36 card items and 7 adventures. The Astralab packs already have their own pictures, so they aren't listed.
- The prompts describe this game's own original characters in one shared painted style. Keep any edits free of other games', studios' and artists' names, and of existing characters.
- If you add cards later, run `python tools/art/make_art_list.py` to rebuild the list.
