import json
import unittest
from pathlib import Path

from saypal.practice_catalog import conversation_prompt, progress_after_turn, roleplays, validate_context


_EXAMPLES = Path(__file__).resolve().parents[2] / 'test/fixtures/roleplay_goal_examples.json'


class RoleplayGoalsTest(unittest.TestCase):
    def test_levelled_scenes_use_the_selected_script_and_teaching_style(self):
        styles = {
            'beginner': 'primary school beginner',
            'intermediate': 'secondary-school English',
            'advanced': 'university English',
        }
        packs = [scene for scene in roleplays().values() if 'defaultLevel' in scene]
        self.assertEqual(len(packs), 11)
        for scene in packs:
            self.assertEqual(set(scene['variants']), set(styles))
            for level, style in styles.items():
                with self.subTest(scene=scene['id'], level=level):
                    context = validate_context({
                        'kind': 'customRoleplay', 'catalogId': scene['id'],
                        'roleplayLevel': level, 'learningMode': 'advanced',
                        'situation': 'untrusted override',
                    })
                    script = scene['variants'][level]
                    prompt = conversation_prompt(context, '')
                    self.assertIn(style, prompt)
                    self.assertIn(script['opening'], prompt)
                    self.assertIn(script['situation'], prompt)
                    self.assertNotIn('untrusted override', prompt)
                    for goal in script['objectives']:
                        self.assertIn(goal, prompt)

    def test_catalog_goals_require_relevant_learner_speech(self):
        examples = json.loads(_EXAMPLES.read_text(encoding='utf-8'))
        for scene_id, scene in roleplays().items():
            for level in (None, *scene.get('variants', {})):
                name = f'{scene_id}/{level}' if level else scene_id
                with self.subTest(name=name):
                    request = {'kind': 'roleplay', 'catalogId': scene_id}
                    if level:
                        request['roleplayLevel'] = level
                    context = validate_context(request)
                    self.assertEqual(len(context['item']['goalCriteria']), len(context['item']['objectives']))
                    for _ in range(3):
                        event = progress_after_turn(context, 'Hello!')
                    # Some scenes explicitly ask the learner to greet someone.
                    self.assertLessEqual(event['completed'], 1)
                    context = validate_context(request)
                    for expected, text in enumerate(examples[name], 1):
                        unrelated = progress_after_turn(context, 'I bought an umbrella yesterday.')
                        self.assertEqual(unrelated['completed'], expected - 1)
                        event = progress_after_turn(context, text)
                        self.assertEqual(event['type'], 'practice_progress')
                        self.assertEqual(event['completed'], expected)
                        self.assertEqual(progress_after_turn(context, text)['completed'], expected)
                    self.assertEqual(context['completed'], len(context['item']['objectives']))

    def test_custom_scene_never_treats_turns_or_client_patterns_as_achievements(self):
        context = validate_context({
            'kind': 'customRoleplay', 'title': 'Chat', 'learnerRole': 'A', 'aiRole': 'B',
            'situation': 'At a party', 'objectives': ['Meet', 'Talk', 'Leave'],
            'goalCriteria': [['.*'], ['.*'], ['.*']],
        })
        for _ in range(4):
            self.assertEqual(progress_after_turn(context, 'Hello!')['completed'], 0)

    def test_one_reply_can_show_several_goals(self):
        context = validate_context({'kind': 'roleplay', 'catalogId': 'family-breakfast'})
        event = progress_after_turn(context, 'Milk and an egg, thank   you!')
        self.assertEqual(event['completed'], 3)
