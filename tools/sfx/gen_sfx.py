"""Generates the game's sound effects with Stable Audio Open 1.0, locally (Apple GPU), in place of
AudioDirector's synthesized ones (Allan, 20/10: "todos os sons feitos por código, faça com a IA").
Writes several takes of each to an out folder as WAV, to be picked and finished by finish_sfx.py.

    uv run --with diffusers --with torch --with torchsde --with transformers --with soundfile \
        --with accelerate --with sentencepiece python3 tools/sfx/gen_sfx.py OUT [name ...]
"""
import os
import sys

sys.setrecursionlimit(100000)

import soundfile as sf
import torch
from diffusers import StableAudioPipeline

NEG = "music, melody, speech, voice, singing, low quality, distorted, clipping"
# name: (prompt, seconds, takes)
SOUNDS = {
    "eco": ("a terrifying deep sub-bass boom that swells into a distorted radio feedback roar, "
            "a huge low metallic resonance rising from underground, electrical interference "
            "crackling, the whole building vibrating, horror film impact, cinematic", 7.0, 4),
    "click": ("a single crisp click of an old bakelite toggle switch on a metal control panel, "
              "close up, dry, foley", 1.0, 3),
    "button": ("a single press of a small mechanical push button on an old metal console, "
               "short plastic click, close up, foley", 1.0, 3),
    "beep": ("a single short electronic confirmation beep from an old 1980s radio console, "
             "clean square tone, close up", 1.0, 3),
    "blip": ("a very short high electronic blip from an old CRT terminal, single tick tone", 0.6, 3),
    "torch": ("an oxy acetylene cutting torch roaring steadily, hissing flame cutting through steel, "
              "constant, close up, industrial", 6.0, 2),
    "tape": ("an old reel to reel tape recorder running, motor whir and tape hiss with soft flutter, "
             "steady, close up", 6.0, 2),
    "creak_loop": ("a heavy rusty steel blast door slowly swinging on its hinges, long deep metallic "
                   "groaning creak, continuous, bunker", 6.0, 2),
    "airless": ("a dull oppressive pressure in the ears, low muffled throbbing hum and a faint high "
                "tinnitus ringing, suffocating, claustrophobic ambience", 6.0, 2),
    "cloth": ("a heavy dusty canvas sheet thrown over a metal cabinet, soft cloth flap and rustle, "
              "close up, foley", 1.5, 3),
    "cork": ("a knuckle tapping on a cork notice board, short dull soft knock, close up, foley", 1.0, 3),
    "babble": ("faint distant radio voices, unintelligible muffled chatter over shortwave radio "
               "static, several people talking far away, no clear words", 6.0, 2),
}


def main() -> None:
    out = sys.argv[1]
    names = sys.argv[2:] or list(SOUNDS)
    os.makedirs(out, exist_ok=True)
    device = "mps" if torch.backends.mps.is_available() else "cpu"
    pipe = StableAudioPipeline.from_pretrained("stabilityai/stable-audio-open-1.0", torch_dtype=torch.float32)
    pipe = pipe.to(device)
    # torchsde's Brownian tree recursed to death on this Mac: plain Gaussian noise per step instead
    # (as ~/ai/sao_gen.py did for the first 19 sounds).
    class _Noise:
        def __init__(self, x):
            self.x = x

        def __call__(self, a, b):
            g = torch.Generator("cpu").manual_seed(int(abs(float(a)) * 1e6) % 2**31)
            return torch.randn(self.x.shape, generator=g).to(self.x.device, self.x.dtype)

    orig_step = pipe.scheduler.step

    def step(model_output, timestep, sample, *a, **k):
        if pipe.scheduler.noise_sampler is None:
            pipe.scheduler.noise_sampler = _Noise(sample)
        return orig_step(model_output, timestep, sample, *a, **k)

    pipe.scheduler.step = step
    for name in names:
        prompt, seconds, takes = SOUNDS[name]
        for k in range(min(takes, int(os.environ.get("SFX_TAKES", "9")))):
            path = os.path.join(out, f"{name}_{k}.wav")
            if os.path.exists(path):
                continue
            pipe.scheduler.noise_sampler = None
            g = torch.Generator("cpu").manual_seed(1000 + k)
            # (at least 3 s: shorter clips crash torchsde's Brownian interval; finish_sfx trims them)
            audio = pipe(prompt, negative_prompt=NEG, num_inference_steps=int(os.environ.get("SFX_STEPS", "100")),
                         audio_end_in_s=max(3.0, seconds), num_waveforms_per_prompt=1, generator=g).audios[0]
            sf.write(path, audio.T.float().cpu().numpy(), pipe.vae.sampling_rate)
            print("wrote", path, flush=True)


if __name__ == "__main__":
    main()
