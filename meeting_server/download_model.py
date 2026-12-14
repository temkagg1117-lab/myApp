"""Pre-download faster-whisper model while online; inference later runs locally."""
import argparse
from faster_whisper import WhisperModel

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--model', default='small', choices=['tiny', 'base', 'small', 'medium', 'large-v3', 'turbo'])
    args = parser.parse_args()
    print(f'Downloading/loading faster-whisper model: {args.model}. First run may take a while.', flush=True)
    WhisperModel(args.model, device='cpu', compute_type='int8')
    print(f'Model {args.model} is cached and ready for local CPU transcription.', flush=True)
