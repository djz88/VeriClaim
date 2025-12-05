import os
import django
import random

def setup_django():
    os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'config.settings')
    django.setup()

def create_test_data():
    setup_django()
    from django.contrib.auth import get_user_model
    from claims.models import Tag, Claim, Evidence

    User = get_user_model()

    print("Deleting old data...")
    User.objects.filter(is_superuser=False).delete()
    Tag.objects.all().delete()
    Claim.objects.all().delete()

    print("Creating users...")
    user1 = User.objects.create_user('john_doe', 'john.doe@example.com', 'password123', bio='Just a regular user.', reputation_score=10)
    editor1 = User.objects.create_user('jane_editor', 'jane.editor@example.com', 'password123', bio='I verify claims.', is_verified_editor=True, reputation_score=100)

    print("Creating tags...")
    tags_data = [
        {'name': 'Politics', 'slug': 'politics', 'color_hex': '#d9534f'},
        {'name': 'Science', 'slug': 'science', 'color_hex': '#5bc0de'},
        {'name': 'Technology', 'slug': 'technology', 'color_hex': '#5cb85c'},
        {'name': 'Health', 'slug': 'health', 'color_hex': '#f0ad4e'},
        {'name': 'Environment', 'slug': 'environment', 'color_hex': '#428bca'},
    ]
    tags = [Tag.objects.create(**data) for data in tags_data]

    print("Creating claims...")
    claims_data = [
        {
            'author': user1,
            'title': 'The sky is blue due to Rayleigh scattering',
            'description': 'A detailed explanation of why the sky appears blue to the human eye.',
            'verification_context': 'This is a well-established scientific fact.',
            'status': Claim.VerificationStatus.VERIFIED,
            'evidence': [
                {'url': 'https://en.wikipedia.org/wiki/Rayleigh_scattering', 'description': 'Wikipedia article.'}
            ],
            'tags': [tags[1]] # Science
        },
        {
            'author': user1,
            'title': 'The moon is made of cheese',
            'description': 'A popular myth that has been debunked.',
            'verification_context': 'This is obviously false.',
            'status': Claim.VerificationStatus.REJECTED,
            'evidence': [
                {'url': 'https://www.nasa.gov/moon', 'description': 'NASA website about the moon.'}
            ],
            'tags': [tags[1]] # Science
        },
        {
            'author': editor1,
            'title': 'New CPU is 50% faster',
            'description': 'A claim from a recent tech presentation about a new processor.',
            'verification_context': 'Needs to be checked against independent benchmarks.',
            'status': Claim.VerificationStatus.UNVERIFIED,
            'evidence': [
                {'url': 'https://example.com/cpu-announcement', 'description': 'Official announcement.'}
            ],
            'tags': [tags[2]] # Technology
        },
        {
            'author': user1,
            'title': 'A new bill was passed in parliament',
            'description': 'Details about a recent piece of legislation.',
            'verification_context': 'I read about it in the news.',
            'status': Claim.VerificationStatus.NEEDS_INFO,
            'evidence': [],
            'tags': [tags[0]] # Politics
        }
    ]

    for data in claims_data:
        evidence_data = data.pop('evidence')
        claim_tags = data.pop('tags')
        claim = Claim.objects.create(**data)
        claim.tags.set(claim_tags)
        for evidence in evidence_data:
            Evidence.objects.create(claim=claim, **evidence)

    print("Test data created successfully!")

if __name__ == '__main__':
    create_test_data()
