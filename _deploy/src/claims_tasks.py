from celery import shared_task
from django.conf import settings
from claims.models import Claim, VerificationLog
from users.models import User
import requests
import json

@shared_task
def verify_claim_with_ai(claim_id):
    try:
        claim = Claim.objects.get(id=claim_id)
    except Claim.DoesNotExist:
        print(f"Claim with ID {claim_id} not found.")
        return

    print(f"AI verification started for Claim ID: {claim.id} - '{claim.statement[:100]}' using provider: {settings.AI_PROVIDER}")

    # Store original statuses to revert on failure
    previous_truthfulness = claim.truthfulness_status
    previous_process_status = claim.process_status

    try:
        ai_response = None
        if settings.AI_PROVIDER == 'gemini':
            # Gemini is generally capable, so we use the detailed prompt.
            system_prompt = (
                "You are a meticulous and skeptical fact-checking AI. Your purpose is to critically evaluate claims and respond ONLY with a single, valid JSON object. "
                "DO NOT write code, conversational text, or anything other than the single JSON object.\n\n"
                "You must categorize claims based on the following strict definitions:\n"
                "- **VERIFIED**: For claims that are factually accurate and supported by a strong consensus in verifiable, established public knowledge.\n"
                "- **REJECTED**: For claims that are factually inaccurate and clearly contradicted by established public knowledge.\n"
                "- **NEEDS_INFO**: For claims that are ambiguous, subjective, open to interpretation, or part of an ongoing debate.\n\n"
                "--- EXAMPLE 1 (TRUE CLAIM) ---\n"
                "Claim: Earth is the third planet from the Sun\n"
                "Your JSON Response: {\"status\": \"VERIFIED\", \"confidence\": 1.0, \"explanation\": \"This is a well-established astronomical fact.\"}\n"
                "--- END EXAMPLE 1 ---\n\n"
                "--- EXAMPLE 2 (FALSE CLAIM) ---\n"
                "Claim: World Population is 8 Million\n"
                "Your JSON Response: {\"status\": \"REJECTED\", \"confidence\": 1.0, \"explanation\": \"The claim is factually incorrect. The world population is over 8 billion.\"}\n"
                "--- END EXAMPLE 2 ---\n\n"
                "--- EXAMPLE 3 (AMBIGUOUS CLAIM) ---\n"
                "Claim: A viral video proves crows are sentient\n"
                "Your JSON Response: {\"status\": \"NEEDS_INFO\", \"confidence\": 0.8, \"explanation\": \"Scientific 'proof' of sentience is complex and a matter of ongoing debate.\"}\n"
                "--- END EXAMPLE 3 ---"
            )
            user_prompt = (
                "Now, critically analyze the new claim below using the same rigorous process and respond in the required JSON format.\n\n"
                "**Claim to Analyze**\n"
                f"Statement: {claim.statement}\n"
                f"Submitter's Context: {claim.submitter_context}\n\n"
                "Your JSON response:"
            )
            combined_prompt = f"{system_prompt}\n\n{user_prompt}"

            from . import gemini_service
            ai_response = gemini_service.get_gemini_verification(combined_prompt)
        
        else:  # Default to ollama, with model-aware prompting
            headers = {'Content-Type': 'application/json'}
            
            # --- Adaptive Prompting Logic ---
            # Use a simpler prompt for less capable models.
            if "smollm" in settings.OLLAMA_MODEL_NAME:
                print(f"Using simple prompt for model: {settings.OLLAMA_MODEL_NAME}")
                simple_prompt = (
                    "You are a fact-checker. Analyze the following claim. "
                    "Respond ONLY with a single JSON object with three keys: 'status', 'confidence', and 'explanation'.\n"
                    "The 'status' must be one of: VERIFIED, REJECTED, or NEEDS_INFO.\n"
                    "The 'confidence' must be a number between 0.0 and 1.0.\n\n"
                    f"Claim to analyze: {claim.statement}\n"
                    f"Context from submitter: {claim.submitter_context}"
                )
                data = {
                    "model": settings.OLLAMA_MODEL_NAME,
                    "prompt": simple_prompt,
                    "stream": False
                }
            else: # Use the advanced prompt for more capable models like mistral
                print(f"Using advanced system prompt for model: {settings.OLLAMA_MODEL_NAME}")
                system_prompt = (
                    "You are a meticulous and skeptical fact-checking AI. Your purpose is to critically evaluate claims and respond ONLY with a single, valid JSON object. "
                    "DO NOT write code, conversational text, or anything other than the single JSON object.\n\n"
                    "You must categorize claims based on the following strict definitions:\n"
                    "- **VERIFIED**: For claims that are factually accurate and supported by a strong consensus in verifiable, established public knowledge.\n"
                    "- **REJECTED**: For claims that are factually inaccurate and clearly contradicted by established public knowledge.\n"
                    "- **NEEDS_INFO**: For claims that are ambiguous, subjective, open to interpretation, or part of an ongoing debate.\n\n"
                    "--- EXAMPLE 1 (TRUE CLAIM) ---\n"
                    "Claim: Earth is the third planet from the Sun\n"
                    "Your JSON Response: {\"status\": \"VERIFIED\", \"confidence\": 1.0, \"explanation\": \"This is a well-established astronomical fact.\"}\n"
                    "--- END EXAMPLE 1 ---\n\n"
                    "--- EXAMPLE 2 (FALSE CLAIM) ---\n"
                    "Claim: World Population is 8 Million\n"
                    "Your JSON Response: {\"status\": \"REJECTED\", \"confidence\": 1.0, \"explanation\": \"The claim is factually incorrect. The world population is over 8 billion.\"}\n"
                    "--- END EXAMPLE 2 ---\n\n"
                    "--- EXAMPLE 3 (AMBIGUOUS CLAIM) ---\n"
                    "Claim: A viral video proves crows are sentient\n"
                    "Your JSON Response: {\"status\": \"NEEDS_INFO\", \"confidence\": 0.8, \"explanation\": \"Scientific 'proof' of sentience is complex and a matter of ongoing debate.\"}\n"
                    "--- END EXAMPLE 3 ---"
                )
                user_prompt = (
                    "Now, critically analyze the new claim below using the same rigorous process and respond in the required JSON format.\n\n"
                    "**Claim to Analyze**\n"
                    f"Statement: {claim.statement}\n"
                    f"Submitter's Context: {claim.submitter_context}\n\n"
                    "Your JSON response:"
                )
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
                    # Raise a specific error if no JSON object is found
                    raise ValueError(f"Could not find a valid JSON object in the AI's response. Full response: '{raw_response_str}'")
            except json.JSONDecodeError as e:
                # Re-raise with context if the extracted string is not valid JSON
                raise ValueError(f"Failed to decode extracted JSON. Content was: '{json_str}'") from e

        if not isinstance(ai_response, dict):
            raise ValueError(f"AI response was not a valid dictionary: {ai_response}")

        # --- Refined and robust response processing ---
        ai_status = ai_response.get('status')
        ai_confidence = ai_response.get('confidence')
        ai_explanation = ai_response.get('explanation', 'No detailed explanation provided by AI.')
        
        # Handle cases where the explanation itself might be a dict
        if isinstance(ai_explanation, dict):
            ai_explanation = ai_explanation.get('text', json.dumps(ai_explanation))

        # Validate required fields are present
        if not all([ai_status, ai_confidence is not None]):
            raise ValueError(f"Incomplete data from AI. Status: {ai_status}, Confidence: {ai_confidence}")

        # Determine new truthfulness status based on AI response
        truthfulness_map = {
            "VERIFIED": Claim.TruthfulnessStatus.TRUE,
            "REJECTED": Claim.TruthfulnessStatus.FALSE,
            "NEEDS_INFO": Claim.TruthfulnessStatus.NEEDS_INFO,
        }
        new_truthfulness = truthfulness_map.get(str(ai_status).upper())

        if new_truthfulness is None:
            raise ValueError(f"Invalid 'status' value from AI: '{ai_status}'")

        # All data is validated, now check for safety guards before updating.
        CONFIDENCE_THRESHOLD = 0.95
        if new_truthfulness == Claim.TruthfulnessStatus.TRUE and float(ai_confidence) < CONFIDENCE_THRESHOLD:
            # SAFETY GUARD: AI is not confident enough to verify as TRUE.
            # Override the AI's verdict and flag for human review.
            claim.truthfulness_status = Claim.TruthfulnessStatus.NEEDS_INFO
            claim.process_status = Claim.ProcessStatus.UNVERIFIED
            claim.ai_confidence_score = float(ai_confidence)
            claim.save()

            VerificationLog.objects.create(
                claim=claim,
                editor=User.objects.get(username='admin'),
                previous_truthfulness=previous_truthfulness,
                new_truthfulness=Claim.TruthfulnessStatus.NEEDS_INFO,
                previous_process_status=previous_process_status,
                new_process_status=Claim.ProcessStatus.UNVERIFIED,
                notes=f"AI Verification Flagged for Review. AI returned 'TRUE' but confidence was low ({float(ai_confidence):.2f}). Original AI explanation: {ai_explanation}"
            )
            print(f"AI verification for Claim ID {claim.id} flagged for human review due to low confidence.")
            return # End the task here

        # If guard is passed, proceed with the AI's verdict.
        claim.truthfulness_status = new_truthfulness
        claim.process_status = Claim.ProcessStatus.VERIFIED_BY_AI
        claim.ai_confidence_score = float(ai_confidence)
        claim.save()

        VerificationLog.objects.create(
            claim=claim,
            editor=User.objects.get(username='admin'), # 'admin' user is guaranteed to exist
            previous_truthfulness=previous_truthfulness,
            new_truthfulness=new_truthfulness,
            previous_process_status=previous_process_status,
            new_process_status=Claim.ProcessStatus.VERIFIED_BY_AI,
            notes=f"AI Verification ({settings.AI_PROVIDER.capitalize()}; Confidence: {float(ai_confidence):.2f}): {ai_explanation}"
        )
        print(f"AI verification completed for Claim ID: {claim.id}. New Truthfulness: {new_truthfulness}, Confidence: {ai_confidence}")

    except (requests.exceptions.RequestException, json.JSONDecodeError, KeyError, ValueError, TypeError) as e:
        error_message = f"AI interaction failed: {type(e).__name__}: {e}"
        print(f"Error during AI verification for Claim ID {claim.id}: {error_message}")
        
        # On failure, ensure claim state is reverted to its original state before this task started.
        claim.truthfulness_status = previous_truthfulness
        claim.process_status = previous_process_status
        claim.save()

        # Create a log entry to record the failure. The status of the claim does not change.
        VerificationLog.objects.create(
            claim=claim,
            editor=User.objects.get(username='admin'),
            previous_truthfulness=previous_truthfulness,
            new_truthfulness=previous_truthfulness,
            previous_process_status=previous_process_status,
            new_process_status=previous_process_status,
            notes=f"AI Verification Failed ({settings.AI_PROVIDER.capitalize()}): {error_message}"
        )
