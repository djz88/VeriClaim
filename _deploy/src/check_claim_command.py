from django.core.management.base import BaseCommand
from django.conf import settings

class Command(BaseCommand):
    help = 'Checks a given claim text using an AI provider via CLI.'

    def add_arguments(self, parser):
        parser.add_argument('claim_text', type=str, help='The text of the claim to be verified.')
        parser.add_argument(
            '--provider',
            type=str,
            help='The AI provider to use (e.g., "gemini" or "ollama"). Defaults to the one in settings.',
            default=settings.AI_PROVIDER
        )

    def handle(self, *args, **options):
        claim_text = options['claim_text']
        provider = options['provider']

        self.stdout.write(f"Verifying claim: '{claim_text}' using AI provider: {provider}")

        prompt = (
            f"Analyze the following claim and provide a verification status (VERIFIED, REJECTED, NEEDS_INFO) "
            f"and a confidence score (0.0-1.0). Also provide a brief explanation.\n\n"
            f"Claim: {claim_text}\n\n"
            f"Respond in JSON format like so: "
            f'{{"status": "VERIFIED", "confidence": 0.9, "explanation": "..."}}'
        )

        ai_response = None
        try:
            if provider == 'gemini':
                if not settings.GEMINI_API_KEY:
                    self.stderr.write(self.style.ERROR("GEMINI_API_KEY is not set in your environment."))
                    return
                from claims import gemini_service # Moved import here
                ai_response = gemini_service.get_gemini_verification(prompt)
            
            elif provider == 'ollama':
                import requests # Moved import here
                import json # Moved import here
                headers = {'Content-Type': 'application/json'}
                data = {
                    "model": settings.OLLAMA_MODEL_NAME,
                    "prompt": prompt,
                    "stream": False
                }
                response = requests.post(settings.OLLAMA_API_URL, headers=headers, json=data, timeout=120)
                response.raise_for_status()
                ollama_data = response.json()
                ai_response_str = ollama_data.get('response', '{}')
                ai_response = json.loads(ai_response_str)
            
            else:
                self.stderr.write(self.style.ERROR(f"Provider '{provider}' is not supported."))
                return

            # Pretty-print the JSON response
            self.stdout.write(self.style.SUCCESS("Verification complete. AI Response:"))
            self.stdout.write(json.dumps(ai_response, indent=2))

        except Exception as e:
            self.stderr.write(self.style.ERROR(f"An error occurred: {e}"))


