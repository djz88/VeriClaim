from celery import shared_task
from django.conf import settings
from claims.models import Claim, VerificationLog
from users.models import User
import requests
import json
import google.generativeai as genai

@shared_task
def verify_claim_with_ai(claim_id):
    try:
        claim = Claim.objects.get(id=claim_id)
    except Claim.DoesNotExist:
        print(f"Claim with ID {claim_id} not found.")
        return

    print(f"AI verification started for Claim ID: {claim.id} - '{claim.title}' using provider: {settings.AI_PROVIDER}")

    prompt = (
        f"Analyze the following claim and provide a verification status (VERIFIED, REJECTED, NEEDS_INFO) "
        f"and a confidence score (0.0-1.0). Also provide a brief explanation.\n\n"
        f"Claim Title: {claim.title}\n"
        f"Claim Description: {claim.description}\n"
        f"Verification Context: {claim.verification_context}\n\n"
        f"Respond in JSON format like so: "
        f'{{"status": "VERIFIED", "confidence": 0.9, "explanation": "..."}}'
    )

    ai_response = None

    try:
        if settings.AI_PROVIDER == 'gemini':
            genai.configure(api_key=settings.GEMINI_API_KEY)
            model = genai.GenerativeModel(settings.GEMINI_MODEL_NAME)
            response = model.generate_content(prompt)
            # The Gemini API returns a response object, and the text is in the 'text' attribute.
            # We assume the model is instructed to return a JSON string.
            # Clean the response to ensure it's valid JSON
            cleaned_response_text = response.text.strip().replace('`', '')
            if cleaned_response_text.startswith('json'):
                cleaned_response_text = cleaned_response_text[4:]
            
            ai_response = json.loads(cleaned_response_text)

        else:  # Default to ollama
            headers = {'Content-Type': 'application/json'}
            data = {
                "model": settings.OLLAMA_MODEL_NAME,
                "prompt": prompt,
                "stream": False
            }
            response = requests.post(settings.OLLAMA_API_URL, headers=headers, json=data, timeout=120)
            response.raise_for_status()
            
            # The Ollama API returns a JSON object where the 'response' key contains the JSON string.
            ollama_data = response.json()
            # The actual response from the model is a string inside the 'response' key
            # We need to parse this inner string as JSON
            ai_response_str = ollama_data.get('response', '{}')
            ai_response = json.loads(ai_response_str)

        # --- Common response processing ---
        ai_status = ai_response.get('status')
        ai_confidence = ai_response.get('confidence')
        ai_explanation = ai_response.get('explanation', 'No explanation provided by AI.')

        status_map = {
            "VERIFIED": Claim.VerificationStatus.VERIFIED,
            "REJECTED": Claim.VerificationStatus.REJECTED,
            "NEEDS_INFO": Claim.VerificationStatus.NEEDS_INFO,
        }
        new_status = status_map.get(ai_status, Claim.VerificationStatus.NEEDS_INFO)

        previous_status = claim.status
        claim.status = new_status
        claim.ai_confidence_score = ai_confidence
        claim.save()

        VerificationLog.objects.create(
            claim=claim,
            editor=User.objects.get(username='admin'),
            previous_status=previous_status,
            new_status=new_status,
            notes=f"AI Verification ({settings.AI_PROVIDER.capitalize()}; Confidence: {ai_confidence}): {ai_explanation}"
        )

        print(f"AI verification completed for Claim ID: {claim.id}. New Status: {new_status}, Confidence: {ai_confidence}")

    except (requests.exceptions.RequestException, ValueError, json.JSONDecodeError) as e:
        error_message = f"AI interaction failed for Claim ID {claim.id} with provider {settings.AI_PROVIDER}: {e}"
        print(error_message)
        claim.status = Claim.VerificationStatus.NEEDS_INFO
        claim.verification_context = (claim.verification_context or '') + f"\n\n{error_message}"
        claim.save()
    except Exception as e:
        error_message = f"An unexpected error occurred during AI verification for Claim ID {claim.id}: {e}"
        print(error_message)
        claim.status = Claim.VerificationStatus.NEEDS_INFO
        claim.verification_context = (claim.verification_context or '') + f"\n\n{error_message}"
        claim.save()

