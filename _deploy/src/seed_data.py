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
        'test_contributor': User.objects.create_user('test_contributor', 'test@example.com', 'test', bio='A user for testing purposes.', reputation_score=0)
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
        {
            'author': users['john'],
            'title': 'The sky appears blue due to a phenomenon called Rayleigh scattering.',
            'description': 'The blue color of the sky is a result of the scattering of sunlight by the Earth\'s atmosphere. This scattering, called Rayleigh scattering, is more effective at short wavelengths (the blue and violet end of the visible spectrum).',
            'verification_context': 'This is a foundational concept in physics and optics, widely taught in schools. My sources are encyclopedic and educational websites that confirm this principle.',
            'truthfulness_status': Claim.TruthfulnessStatus.TRUE,
            'process_status': Claim.ProcessStatus.VERIFIED_BY_HUMAN,
            'evidence': [
                {'url': 'https://en.wikipedia.org/wiki/Rayleigh_scattering', 'description': 'The comprehensive Wikipedia article explaining the physics in detail.'},
                {'url': 'https://science.howstuffworks.com/nature/natural-phenomena/sky.htm', 'description': 'A clear, easy-to-understand explanation of why the sky is blue.'}
            ],
            'tags': [tags['science']],
            'log': {
                'editor': users['editor_mike'],
                'notes': 'Confirmed with standard physics references and educational materials. The explanation is sound.',
                'previous_truthfulness': Claim.TruthfulnessStatus.NEEDS_INFO,
                'previous_process_status': Claim.ProcessStatus.UNVERIFIED,
            }
        },
        {
            'author': users['sara'],
            'title': 'The Great Wall of China is the only man-made object visible from the moon.',
            'description': 'A persistent myth claims that astronauts can see the Great Wall of China from the moon with the naked eye.',
            'verification_context': 'This is a very common myth, but I\'ve seen multiple astronauts debunk it. It\'s just too narrow to be seen from that distance.',
            'truthfulness_status': Claim.TruthfulnessStatus.FALSE,
            'process_status': Claim.ProcessStatus.VERIFIED_BY_AI,
            'evidence': [
                {'url': 'https://www.nasa.gov/vision/space/workinginspace/great_wall.html', 'description': 'NASA article explicitly debunking the myth.'},
                {'url': 'https://www.scientificamerican.com/article/is-chinas-great-wall-visible-from-space/', 'description': 'Scientific American article providing further context and astronaut quotes.'}
            ],
            'tags': [tags['history'], tags['hoax']],
            'log': {
                'editor': users['editor_jane'],
                'notes': 'AI verification confirmed this is a common myth. Multiple astronaut accounts and scientific articles corroborate that it is not visible from the moon, or even low Earth orbit, without aid.',
                'previous_truthfulness': Claim.TruthfulnessStatus.NEEDS_INFO,
                'previous_process_status': Claim.ProcessStatus.UNVERIFIED,
            }
        },
        {
            'author': users['sara'],
            'title': 'A new "Quantum" CPU has achieved a 1000% performance increase in consumer applications.',
            'description': 'A recent tech presentation showcased a new processor with alleged "quantum-entangled cores" that dramatically speeds up everyday tasks like web browsing and gaming.',
            'verification_context': 'The claim seems extraordinary. The only source is the company\'s own marketing presentation. It requires independent benchmarks and verification from third-party reviewers.',
            'truthfulness_status': Claim.TruthfulnessStatus.NEEDS_INFO,
            'process_status': Claim.ProcessStatus.UNVERIFIED,
            'evidence': [
                {'url': 'https://example.com/quantum-cpu-announcement', 'description': 'The official product announcement page and promotional video.'}
            ],
            'tags': [tags['technology']]
        },
        {
            'author': users['lisa'],
            'title': 'The Declaration of Independence was signed on July 4, 1776.',
            'description': 'A common belief is that the Declaration of Independence was signed by the majority of delegates on the day it was adopted.',
            'verification_context': 'While the document was adopted on July 4th, the famous engrossed copy was not signed by most delegates until nearly a month later, on August 2, 1776.',
            'truthfulness_status': Claim.TruthfulnessStatus.FALSE,
            'process_status': Claim.ProcessStatus.VERIFIED_BY_HUMAN,
            'evidence': [
                {'url': 'https://www.archives.gov/founding-docs/declaration-transcript', 'description': 'The U.S. National Archives, which states the signing date of the engrossed copy was August 2, 1776.'}
            ],
            'tags': [tags['history']],
            'log': {
                'editor': users['editor_jane'],
                'notes': 'This is a common misconception. The date of adoption is confused with the date of the formal signing of the final document. The primary source from the National Archives confirms the August 2nd date.',
                'previous_truthfulness': Claim.TruthfulnessStatus.NEEDS_INFO,
                'previous_process_status': Claim.ProcessStatus.UNVERIFIED,
            }
        },
        {
            'author': users['peter'],
            'title': 'Organic farming alone can sustainably feed the global population.',
            'description': 'A draft claim exploring whether a worldwide switch to purely organic agriculture is a viable solution for global food security.',
            'verification_context': 'This is a complex topic with many differing expert opinions. I am still gathering sources on crop yields, land use, and economic feasibility. It is not ready for review.',
            'truthfulness_status': Claim.TruthfulnessStatus.NEEDS_INFO,
            'process_status': Claim.ProcessStatus.DRAFT,
            'evidence': [],
            'tags': [tags['environment'], tags['health'], tags['economics']]
        },
        {
            'author': users['test_contributor'],
            'title': 'The Earth is flat and the moon is a hologram.',
            'description': 'This claim asserts that the Earth is not a sphere but a flat disc, and the moon is merely a holographic projection. This is a common conspiracy theory used for testing purposes.',
            'verification_context': 'This claim is designed to test notification and logging systems. It should be easily rejected.',
            'truthfulness_status': Claim.TruthfulnessStatus.FALSE,
            'process_status': Claim.ProcessStatus.VERIFIED_BY_HUMAN,
            'evidence': [
                {'url': 'https://en.wikipedia.org/wiki/Flat_Earth', 'description': 'Wikipedia article on the history of Flat Earth theories.'},
                {'url': 'https://www.nasa.gov/topics/moon-to-mars/overview', 'description': 'NASA\'s official moon information, contradicting hologram claims.'}
            ],
            'tags': [tags['hoax'], tags['science']],
            'log': {
                'editor': users['editor_jane'],
                'notes': 'This claim combines two thoroughly debunked conspiracy theories. Multiple scientific observations and space missions confirm a spherical Earth and a physical moon.',
                'previous_truthfulness': Claim.TruthfulnessStatus.NEEDS_INFO,
                'previous_process_status': Claim.ProcessStatus.UNVERIFIED,
            }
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
                previous_truthfulness=log_data['previous_truthfulness'],
                new_truthfulness=claim.truthfulness_status,
                previous_process_status=log_data['previous_process_status'],
                new_process_status=claim.process_status,
                notes=log_data['notes']
            )
            Notification.objects.create(
                recipient=claim.author,
                verb=f"Your claim '{claim.title[:30]}...' was reviewed",
                target_object=claim
            )

def create_procedural_claims(Claim, users, tags, VerificationLog):
    """Generates a larger number of randomized, more realistic claims to populate the database."""
    print("Generating a large number of procedural claims...")
    
    # Templates with explicit keys to map fillers to {} placeholders in order
    claim_templates = [
        {
            "title": "Eating {} for breakfast improves {} by {}%.",
            "desc": "A new study claims that regular consumption of {} in the morning can boost {} performance, citing a {}% increase in participants.",
            "context": "The study was published in a lesser-known journal. Further peer review and replication are needed to confirm these findings.",
            "tags_keys": ['health', 'science'],
            "keys": ["food", "cognitive_trait", "percentage"]
        },
        {
            "title": "Local government announces new {} tax to fund {} infrastructure.",
            "desc": "Sources within the city council suggest a {}% tax will be levied on {} to finance urgent repairs for {}. Details are still emerging.",
            "context": "Rumors are circulating, but no official announcement has been made. The public is awaiting clarification.",
            "tags_keys": ['politics', 'economics'],
            "keys": ["tax_subject", "infrastructure"] 
        },
        {
            "title": "Viral video shows {} proving {} are sentient.",
            "desc": "A video circulating online depicts {} exhibiting complex behaviors that some interpret as evidence of sentience in {}. Scientific community remains skeptical.",
            "context": "The video lacks scientific controls and could be misinterpreted. Animal behaviorists are investigating.",
            "tags_keys": ['science', 'hoax'],
            "keys": ["animal", "animal"]  # FIXED: Two keys provided for two placeholders in title
        },
        {
            "title": "Ancient {} ruins discovered in {} desert, rewriting history.",
            "desc": "Archaeologists have reportedly unearthed a vast network of {} ruins in the {} desert, potentially pushing back the timeline of human civilization in the region.",
            "context": "Excavation is in early stages. While promising, claims of 'rewriting history' are premature until full analysis.",
            "tags_keys": ['history'],
            "keys": ["ancient_civilization", "geographic_feature"]
        },
        {
            "title": "New {} technology promises {} to reduce {} emissions by {}%.",
            "desc": "A startup unveils a {} technology that they claim will {} and drastically cut {} emissions, boasting a {}% reduction over current methods.",
            "context": "The technology is still in prototype phase. Independent validation of its efficiency and scalability is required.",
            "tags_keys": ['technology', 'environment'],
            "keys": ["tech_type", "action", "emission_type", "percentage"]
        },
    ]

    fillers = {
        "food": ["avocado", "blueberries", "oatmeal", "kale smoothie", "almonds"],
        "cognitive_trait": ["memory", "focus", "alertness", "problem-solving skills", "mood"],
        "percentage": ["10", "15", "20", "25", "30", "50"],
        "tax_subject": ["single-use plastics", "sugar-sweetened beverages", "online streaming services", "large vehicles"],
        "infrastructure": ["public transport", "water treatment plants", "road networks", "broadband internet"],
        "animal": ["dolphins", "crows", "octopuses", "dogs", "elephants"],
        "ancient_civilization": ["Egyptian", "Roman", "Mayan", "Sumerian", "Indus Valley"],
        "geographic_feature": ["Sahara", "Gobi", "Atacama", "Mojave"],
        "tech_type": ["AI-powered", "blockchain-based", "nano-material", "biometric", "quantum"],
        "action": ["optimize energy usage", "capture carbon", "purify water", "enhance crop yields"],
        "emission_type": ["carbon", "methane", "industrial", "agricultural"],
    }

    user_list = list(users.values())
    
    for i in range(20): # Generate 20 procedural claims
        template = random.choice(claim_templates)
        
        # Select fillers
        values_map = {k: random.choice(fillers[k]) for k in template['keys']}
        
        # Arguments for title format
        title_args = [values_map[k] for k in template['keys']]
        title = template["title"].format(*title_args)
        
        # Manually map arguments for description based on the specific template logic
        desc_args = []
        if "food" in template['keys']:
             desc_args = [values_map['food'], values_map['cognitive_trait'], values_map['percentage']]
        elif "tax_subject" in template['keys']:
             p_val = random.choice(fillers['percentage'])
             desc_args = [p_val, values_map['tax_subject'], values_map['infrastructure']]
        elif "animal" in template['keys']:
             desc_args = [values_map['animal'], values_map['animal']]
        elif "ancient_civilization" in template['keys']:
             desc_args = [values_map['ancient_civilization'], values_map['geographic_feature']]
        elif "tech_type" in template['keys']:
             desc_args = [values_map['tech_type'], values_map['action'], values_map['emission_type'], values_map['percentage']]

        description = template["desc"].format(*desc_args)
        verification_context = template["context"]

        author = random.choice(user_list)
        
        # Random statuses
        truthfulness_options = [Claim.TruthfulnessStatus.TRUE, Claim.TruthfulnessStatus.FALSE, Claim.TruthfulnessStatus.NEEDS_INFO]
        process_options = [Claim.ProcessStatus.DRAFT, Claim.ProcessStatus.UNVERIFIED, Claim.ProcessStatus.VERIFIED_BY_HUMAN, Claim.ProcessStatus.VERIFIED_BY_AI]
        
        truthfulness = random.choice(truthfulness_options)
        process = random.choice(process_options)

        # Ensure consistency
        if process in [Claim.ProcessStatus.VERIFIED_BY_AI, Claim.ProcessStatus.VERIFIED_BY_HUMAN] and truthfulness == Claim.TruthfulnessStatus.NEEDS_INFO:
            truthfulness = random.choice([Claim.TruthfulnessStatus.TRUE, Claim.TruthfulnessStatus.FALSE])
        
        if truthfulness in [Claim.TruthfulnessStatus.TRUE, Claim.TruthfulnessStatus.FALSE] and process in [Claim.ProcessStatus.DRAFT, Claim.ProcessStatus.UNVERIFIED]:
             process = random.choice([Claim.ProcessStatus.VERIFIED_BY_AI, Claim.ProcessStatus.VERIFIED_BY_HUMAN])

        claim = Claim.objects.create(
            author=author,
            title=title[:255],
            description=description,
            verification_context=verification_context,
            truthfulness_status=truthfulness,
            process_status=process
        )
        
        # Add tags
        tag_objs = [tags[t_key] for t_key in template['tags_keys']]
        claim.tags.set(tag_objs)

        # Create log if verified
        if process in [Claim.ProcessStatus.VERIFIED_BY_HUMAN, Claim.ProcessStatus.VERIFIED_BY_AI]:
            editor = random.choice([users['editor_jane'], users['editor_mike']])
            log_notes = f"Procedural verification: Claim assessed as {truthfulness.label} by {process.label}."
            VerificationLog.objects.create(
                claim=claim,
                editor=editor,
                previous_truthfulness=Claim.TruthfulnessStatus.NEEDS_INFO,
                new_truthfulness=truthfulness,
                previous_process_status=Claim.ProcessStatus.UNVERIFIED,
                new_process_status=process,
                notes=log_notes
            )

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
    
    # PASS VerificationLog HERE
    create_procedural_claims(Claim, users, tags, VerificationLog)

    print("\nTest data created successfully!")
    print(f"Total Users: {User.objects.count()}")
    print(f"Total Tags: {Tag.objects.count()}")
    print(f"Total Claims: {Claim.objects.count()}")
    print(f"Total Evidence: {Evidence.objects.count()}")
    print(f"Total Verification Logs: {VerificationLog.objects.count()}")
    print(f"Total Notifications: {Notification.objects.count()}")

if __name__ == '__main__':
    main()
