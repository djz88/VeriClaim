import os
import django
import random
from datetime import timedelta

def setup_django():
    """Initializes the Django environment."""
    os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'config.settings')
    django.setup()

def clear_data(User, Tag, Claim, Notification, VerificationLog):
    """Deletes old data before seeding."""
    print("Deleting old data...")
    User.objects.filter(is_superuser=False).delete()
    Tag.objects.all().delete()
    Claim.objects.all().delete()
    Notification.objects.all().delete()
    VerificationLog.objects.all().delete()

def create_users(User):
    """Creates a set of test users with different roles."""
    print("Creating users...")
    users = {
        'john': User.objects.create_user('john_doe', 'john.doe@example.com', 'password123', bio='Just a regular user who submits interesting claims.', reputation_score=25),
        'sara': User.objects.create_user('sara_connors', 'sara.c@example.com', 'password123', bio='Technology enthusiast and prolific writer.', reputation_score=50),
        'peter': User.objects.create_user('peter_jones', 'p.jones@example.com', 'password123', bio='Loves to read and ask questions.', reputation_score=10),
        'lisa': User.objects.create_user('lisa_ray', 'lisa.ray@example.com', 'password123', bio='History buff.', reputation_score=5),
        'editor_jane': User.objects.create_user('jane_editor', 'jane.editor@example.com', 'password123', bio='I verify claims with a keen eye for detail.', is_verified_editor=True, is_staff=True, reputation_score=150),
        'editor_mike': User.objects.create_user('mike_reviewer', 'mike.r@example.com', 'password123', bio='Science and environment editor.', is_verified_editor=True, reputation_score=120),
        'testuser': User.objects.create_user('testuser', 'test@example.com', 'test', bio='A user for testing purposes.', reputation_score=0)
    }
    return users

def create_tags(Tag):
    """Creates a set of tags for categorizing claims."""
    print("Creating tags...")
    tags_data = [
        {'name': 'Politics', 'slug': 'politics', 'color_hex': '#c0392b'},
        {'name': 'Science', 'slug': 'science', 'color_hex': '#2980b9'},
        {'name': 'Technology', 'slug': 'technology', 'color_hex': '#27ae60'},
        {'name': 'Health', 'slug': 'health', 'color_hex': '#f39c12'},
        {'name': 'Environment', 'slug': 'environment', 'color_hex': '#8e44ad'},
        {'name': 'Economics', 'slug': 'economics', 'color_hex': '#16a085'},
        {'name': 'Hoax', 'slug': 'hoax', 'color_hex': '#7f8c8d'},
        {'name': 'History', 'slug': 'history', 'color_hex': '#d35400'},
    ]
    return {tag['slug']: Tag.objects.create(**tag) for tag in tags_data}

def create_hardcoded_claims(Claim, users, tags, Evidence, VerificationLog, Notification, ContentType):
    """Creates a rich set of specific, hand-crafted claims."""
    print("Creating hand-coded claims, evidence, logs, and notifications...")
    
    claim_content_type = ContentType.objects.get_for_model(Claim)
    
    claims_data = [
        # ... (same claims as before) ...
        {
            'author': users['john'],
            'title': 'The sky is blue due to Rayleigh scattering',
            'description': 'A detailed explanation of why the sky appears blue. The effect is more pronounced for shorter wavelengths.',
            'verification_context': 'This is a well-established scientific fact taught in physics.',
            'status': Claim.VerificationStatus.VERIFIED,
            'evidence': [
                {'url': 'https://en.wikipedia.org/wiki/Rayleigh_scattering', 'description': 'Wikipedia article.'},
                {'url': 'https://science.howstuffworks.com/nature/natural-phenomena/sky.htm', 'description': 'HowStuffWorks explanation.'}
            ],
            'tags': [tags['science']],
            'log': {'editor': users['editor_mike'], 'notes': 'Confirmed with standard physics references.'}
        },
        {
            'author': users['sara'],
            'title': 'The moon is made of green cheese',
            'description': 'A popular myth that has been repeatedly debunked by lunar missions.',
            'verification_context': 'This is obviously false, but worth having a canonical claim for.',
            'status': Claim.VerificationStatus.REJECTED,
            'evidence': [
                {'url': 'https://www.nasa.gov/moon-to-mars/moon-missions', 'description': 'NASA website detailing lunar composition.'}
            ],
            'tags': [tags['science'], tags['hoax']],
            'log': {'editor': users['editor_jane'], 'notes': 'Debunked by all lunar sample returns.'}
        },
        {
            'author': users['sara'],
            'title': 'New "Quantum" CPU is 1000% faster in consumer applications',
            'description': 'A claim from a recent tech presentation about a new processor.',
            'verification_context': 'Needs to be checked against independent benchmarks. The company presentation is the only source so far.',
            'status': Claim.VerificationStatus.UNVERIFIED,
            'evidence': [
                {'url': 'https://example.com/cpu-announcement', 'description': 'Official announcement video.'}
            ],
            'tags': [tags['technology']]
        },
        {
            'author': users['john'],
            'title': 'A new bill about carbon taxes was secretly passed',
            'description': 'Details about a supposed recent piece of legislation that was not covered by the media.',
            'verification_context': 'I read about it on a forum. I can\'t find a primary source.',
            'status': Claim.VerificationStatus.NEEDS_INFO,
            'evidence': [],
            'tags': [tags['politics'], tags['economics']]
        },
        {
            'author': users['lisa'],
            'title': 'The Library of Alexandria was burned down in a single event',
            'description': 'A common misconception about the decline of the great library.',
            'verification_context': 'Most historians agree the decline was gradual, not a single catastrophic fire.',
            'status': Claim.VerificationStatus.VERIFIED,
            'evidence': [
                {'url': 'https://en.wikipedia.org/wiki/Destruction_of_the_Library_of_Alexandria', 'description': 'Wikipedia article on the subject.'}
            ],
            'tags': [tags['history'], tags['hoax']],
            'log': {'editor': users['editor_jane'], 'notes': 'The single-event theory is a popular myth. Confirmed historical consensus points to a gradual decline.'}
        },
        {
            'author': users['peter'],
            'title': 'Organic farming can feed the world',
            'description': 'A draft claim exploring the scalability of organic agriculture.',
            'verification_context': 'I am still gathering sources for this. It is not ready for review.',
            'status': Claim.VerificationStatus.DRAFT,
            'evidence': [],
            'tags': [tags['environment'], tags['health']]
        },
        {
            'author': users['testuser'],
            'title': 'The Earth is flat',
            'description': 'A claim that the Earth is a flat plane, not a sphere. This is a common conspiracy theory.',
            'verification_context': 'This is used for testing notifications and verification logs.',
            'status': Claim.VerificationStatus.REJECTED,
            'evidence': [
                {'url': 'https://en.wikipedia.org/wiki/Flat_Earth', 'description': 'Wikipedia article on the history of Flat Earth theories.'}
            ],
            'tags': [tags['hoax'], tags['science']],
            'log': {'editor': users['editor_jane'], 'notes': 'This is a well-known and thoroughly debunked conspiracy theory.'}
        },
    ]

    for data in claims_data:
        evidence_data = data.pop('evidence', [])
        claim_tags = data.pop('tags', [])
        log_data = data.pop('log', None)
        
        claim = Claim.objects.create(**data)
        claim.tags.set(claim_tags)
        
        for evidence in evidence_data:
            Evidence.objects.create(claim=claim, **evidence)
            
        if log_data:
            VerificationLog.objects.create(
                claim=claim,
                editor=log_data['editor'],
                previous_status=Claim.VerificationStatus.UNVERIFIED,
                new_status=claim.status,
                notes=log_data['notes']
            )
            Notification.objects.create(
                recipient=claim.author,
                verb=f"Your claim '{claim.title[:30]}...' was reviewed",
                target_object=claim
            )

def create_procedural_claims(Claim, users, tags):
    """Generates a larger number of randomized claims to populate the database."""
    print("Generating a large number of procedural claims...")
    
    claim_subjects = ["New Study Finds", "Experts Claim", "Viral Post Alleges", "Leaked Document Shows", "Historical Record Indicates"]
    claim_objects = ["Coffee", "Sleep Patterns", "Local Wildlife", "A Specific Politician", "Electric Cars", "Social Media Trends", "Ancient Rome", "A New Gadget"]
    claim_predicates = ["Cures Insomnia", "Causes Hair Loss", "Is a Hoax", "Will Double in Price", "Is Secretly an Alien", "Improves Memory", "Is Not What It Seems"]
    
    user_list = list(users.values())
    tag_list = list(tags.values())
    statuses = [s[0] for s in Claim.VerificationStatus.choices]

    for i in range(15):
        title = f"{random.choice(claim_subjects)} {random.choice(claim_objects)} {random.choice(claim_predicates)}"
        author = random.choice(user_list)
        status = random.choice(statuses)

        claim = Claim.objects.create(
            author=author,
            title=title,
            description=f"This is a procedurally generated claim (number {i+1}) about '{title}'. Its purpose is to populate the database for testing.",
            verification_context="This claim was generated automatically by the seed script.",
            status=status
        )
        
        # Add 1 to 3 random tags
        num_tags = random.randint(1, 3)
        random_tags = random.sample(tag_list, num_tags)
        claim.tags.set(random_tags)


def main():
    """Main function to run the seeding process."""
    setup_django()
    from django.contrib.auth import get_user_model
    from django.contrib.contenttypes.models import ContentType
    from claims.models import Tag, Claim, Evidence, VerificationLog
    from users.models import Notification

    User = get_user_model()
    
    clear_data(User, Tag, Claim, Notification, VerificationLog)
    users = create_users(User)
    tags = create_tags(Tag)
    create_hardcoded_claims(Claim, users, tags, Evidence, VerificationLog, Notification, ContentType)
    create_procedural_claims(Claim, users, tags)

    print("\nTest data created successfully!")
    print(f"Total Users: {User.objects.count()}")
    print(f"Total Tags: {Tag.objects.count()}")
    print(f"Total Claims: {Claim.objects.count()}")
    print(f"Total Evidence: {Evidence.objects.count()}")
    print(f"Total Verification Logs: {VerificationLog.objects.count()}")
    print(f"Total Notifications: {Notification.objects.count()}")

if __name__ == '__main__':
    main()
