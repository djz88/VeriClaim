import google.generativeai as genai
from django.conf import settings
import json

def get_gemini_verification(prompt: str) -> dict:
    """
    Calls the Gemini API to get a verification for a claim.
    """
    genai.configure(api_key=settings.GEMINI_API_KEY)
    model = genai.GenerativeModel(settings.GEMINI_MODEL_NAME)
    
    response = model.generate_content(prompt)
    
    # Clean the response to ensure it's valid JSON
    cleaned_response_text = response.text.strip().replace('`', '')
    if cleaned_response_text.startswith('json'):
        cleaned_response_text = cleaned_response_text[4:]
        
    return json.loads(cleaned_response_text)
