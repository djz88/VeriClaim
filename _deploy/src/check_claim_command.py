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

        # Replicate the system/user prompt structure from the main app
        system_prompt = (
            "You are a fact-checking AI. Respond ONLY with a single, valid JSON object containing 'status', 'confidence', and 'explanation'. "
            "DO NOT write code or conversational text."
        )
        user_prompt = f"Analyze the following claim:\n\nClaim: {claim_text}"

        ai_response = None
        try:
            if provider == 'gemini':
                if not settings.GEMINI_API_KEY:
                    self.stderr.write(self.style.ERROR("GEMINI_API_KEY is not set in your environment."))
                    return
                
                from claims import gemini_service # Moved import here
                combined_prompt = f"{system_prompt}\n{user_prompt}"
                ai_response = gemini_service.get_gemini_verification(combined_prompt)
            
            elif provider == 'ollama':
                import requests # Moved import here
                import json # Moved import here
                headers = {'Content-Type': 'application/json'}
                data = {
                    "model": settings.OLLAMA_MODEL_NAME,
                    "system": system_prompt,
                    "prompt": user_prompt,
                    "stream": False
                }
                response = requests.post(settings.OLLAMA_API_URL, headers=headers, json=data, timeout=120)
                response.raise_for_status()
                ollama_data = response.json()
                raw_response_str = ollama_data.get('response')

                if not raw_response_str or not raw_response_str.strip():
                    raise ValueError("AI returned an empty or whitespace-only response.")

                # Attempt to extract a JSON object from the potentially messy string
                json_str = ""
                try:
                    start_index = raw_response_str.find('{')
                    end_index = raw_response_str.rfind('}')
                    if start_index != -1 and end_index != -1 and end_index > start_index:
                        json_str = raw_response_str[start_index:end_index+1]
                        ai_response = json.loads(json_str)
                    else:
                        raise ValueError(f"Could not find a valid JSON object in the AI's response. Full response: '{raw_response_str}'")
                except json.JSONDecodeError as e:
                    raise ValueError(f"Failed to decode extracted JSON. Content was: '{json_str}'") from e
            
            else:
                self.stderr.write(self.style.ERROR(f"Provider '{provider}' is not supported."))
                return

            # Pretty-print the JSON response
            self.stdout.write(self.style.SUCCESS("Verification complete. AI Response:"))
            self.stdout.write(json.dumps(ai_response, indent=2))

        except Exception as e:
            self.stderr.write(self.style.ERROR(f"An error occurred: {e}"))


