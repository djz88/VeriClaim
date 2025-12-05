from celery import shared_task
from claims.models import Claim, VerificationLog
from users.models import User
import requests
from decouple import config

@shared_task
def verify_claim_with_ai(claim_id):
    # This task will be triggered by the web application to perform AI verification asynchronously.

    try:
        claim = Claim.objects.get(id=claim_id)
    except Claim.DoesNotExist:
        print(f"Claim with ID {claim_id} not found.")
        return

    # Placeholder for AI agent interaction
    # In a real scenario, this would involve calling the ollama_sidecar service
    # and parsing its response to update claim status and confidence.
    print(f"AI verification started for Claim ID: {claim.id} - '{claim.title}'")

    ollama_url = config('OLLAMA_API_URL', default='http://ollama_sidecar:11434/api/generate')
    model_name = config('OLLAMA_MODEL_NAME', default='llama2') # Configurable LLM model

    prompt = (
        f"Analyze the following claim and provide a verification status (VERIFIED, REJECTED, NEEDS_INFO) "
        f"and a confidence score (0.0-1.0). Also provide a brief explanation.\n\n"
        f"Claim Title: {claim.title}\n"
        f"Claim Description: {claim.description}\n"
        f"Verification Context: {claim.verification_context}\n\n"
        f"Respond in JSON format like so: "
        f'{{"status": "VERIFIED", "confidence": 0.9, "explanation": "..."}}'
    )

    headers = {'Content-Type': 'application/json'}
    data = {
        "model": model_name,
        "prompt": prompt,
        "stream": False # We want a single response
    }

    try:
        response = requests.post(ollama_url, headers=headers, json=data, timeout=120)
        response.raise_for_status() # Raise HTTPError for bad responses (4xx or 5xx) 
        
        ai_response = response.json()
        
        # Parse AI response (assuming the AI strictly adheres to the JSON format)
        ai_status = ai_response.get('status')
        ai_confidence = ai_response.get('confidence')
        ai_explanation = ai_response.get('explanation', 'No explanation provided by AI.')

        # Map AI status to Django Claim status choices
        status_map = {
            "VERIFIED": Claim.VerificationStatus.VERIFIED,
            "REJECTED": Claim.VerificationStatus.REJECTED,
            "NEEDS_INFO": Claim.VerificationStatus.NEEDS_INFO,
        }
        new_status = status_map.get(ai_status, Claim.VerificationStatus.NEEDS_INFO) # Default to NEEDS_INFO if AI gives unexpected status

        # Update claim
        previous_status = claim.status
        claim.status = new_status
        claim.ai_confidence_score = ai_confidence
        claim.save()

        # Create VerificationLog entry for AI action
        VerificationLog.objects.create(
            claim=claim,
            editor=User.objects.get(username='admin'), # Assuming 'admin' is the AI user or a system user
            previous_status=previous_status,
            new_status=new_status,
            notes=f"AI Verification (Confidence: {ai_confidence}): {ai_explanation}"
        )

        print(f"AI verification completed for Claim ID: {claim.id}. New Status: {new_status}, Confidence: {ai_confidence}")

    except requests.exceptions.RequestException as e:
        print(f"HTTP request to Ollama failed for Claim ID {claim.id}: {e}")
        # Optionally, update claim status to indicate AI failure or re-queue
        claim.status = Claim.VerificationStatus.NEEDS_INFO
        claim.verification_context = (claim.verification_context or '') + \
                                     f"\n\nAI verification failed: {e}"
        claim.save()
    except ValueError as e: # For JSON decoding errors
        print(f"Failed to parse AI response for Claim ID {claim.id}: {e}")
        claim.status = Claim.VerificationStatus.NEEDS_INFO
        claim.verification_context = (claim.verification_context or '') + \
                                     f"\n\nAI response parsing failed: {e}"
        claim.save()
    except Exception as e:
        print(f"An unexpected error occurred during AI verification for Claim ID {claim.id}: {e}")
        claim.status = Claim.VerificationStatus.NEEDS_INFO
        claim.verification_context = (claim.verification_context or '') + \
                                     f"\n\nUnexpected error during AI verification: {e}"
        claim.save()
