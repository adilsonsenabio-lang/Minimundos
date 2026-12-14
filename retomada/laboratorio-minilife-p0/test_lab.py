import json
import unittest
from dataclasses import replace
from lab import Context, Memory, resolve, prompt, baseline_proxy

A=Context("Acacia","ball","neutral","dislikes","rested")
F=Context("Favo","ball","neutral","likes","rested")
T=replace(F,event="enjoyed",energy="tired")
B=replace(F,event="unpleasant")
U=replace(F,event="unknown",energy="unknown",preference="unknown")
M=replace(F, memories=(Memory("m1","Favo","ball","unpleasant"),))
N={"emotion":"neutral","preference":"likes","need":"none","intent":"interested","memory":None}
MOUT=dict(N,intent="hesitate",memory="m1")

CASES=[
 ("mesma bola: Acácia",A,dict(N,preference="dislikes",intent="hesitate")),
 ("mesma bola: Favo",F,N),
 ("gosta mas cansou",T,dict(N,emotion="pleased",need="rest",intent="pause")),
 ("experiência ruim apesar da preferência",B,dict(N,emotion="uneasy",intent="hesitate")),
 ("lembrança pertinente muda interpretação",M,MOUT),
 ("sem evidências",U,dict(N,emotion="unknown",preference="unknown",need="unknown",intent="unknown"))
]

def sim(c,d):
 return resolve(c,json.dumps(d))

class LabTest(unittest.TestCase):
 def test_01_fixtures(self):
  for name,c,d in CASES:
   with self.subTest(name=name):
    self.assertEqual(sim(c,d),dict(source="simulated",reason="validated",reflection=d))
 def test_02_same_activity_distinct(self):
  self.assertEqual(baseline_proxy(A),baseline_proxy(F))
  self.assertNotEqual(sim(A,CASES[0][2])["reflection"],sim(F,N)["reflection"])
 def test_03_memory_makes_difference(self):
  self.assertEqual(sim(M,N)["reflection"]["intent"],"interested")
  self.assertEqual(sim(M,MOUT)["reflection"]["intent"],"hesitate")
 def test_04_invented_memory(self):
  self.assertEqual(sim(F,MOUT)["reason"],"invalid_memory")
 def test_05_cross_actor(self):
  c=replace(M,memories=(Memory("m1","Acacia","ball","unpleasant"),))
  self.assertEqual(sim(c,MOUT)["reason"],"invalid_memory")
  self.assertNotIn("m1",prompt(c))
 def test_06_wrong_activity(self):
  c=replace(M,memories=(Memory("m1","Favo","pond","unpleasant"),))
  self.assertEqual(sim(c,MOUT)["reason"],"invalid_memory")
 def test_07_ambiguous_id(self):
  c=replace(M,memories=M.memories+(Memory("m1","Favo","ball","enjoyed"),))
  self.assertEqual(sim(c,MOUT)["reason"],"invalid_memory")
 def test_08_fabricated_observation(self):
  self.assertEqual(sim(U,N)["reason"],"unsupported_interpretation")
 def test_09_need_not_overridden(self):
  self.assertEqual(sim(T,N)["reflection"]["need"],"rest")
 def test_10_acceptance_not_a_field(self):
  self.assertEqual(sim(F,dict(N,action="accept"))["reason"],"invalid_shape")
 def test_11_free_text_rejected(self):
  self.assertEqual(sim(F,dict(N,intent="Vou pegar a bola agora"))["reason"],"unsupported_interpretation")
 def test_12_invalid_json_fallback(self):
  r=resolve(F,"not json")
  self.assertEqual(r,dict(source="native_fallback",reason="invalid_json",reflection=N))
 def test_13_duplicate_key(self):
  self.assertEqual(resolve(F,'{"memory":null,"memory":null}')["reason"],"invalid_json")
 def test_14_size(self):
  self.assertEqual(resolve(F," " * 513)["reason"],"size_or_type")
 def test_15_invalid_types(self):
  self.assertEqual(sim(F,dict(N,need=[]))["reason"],"invalid_shape")
  self.assertEqual(sim(F,dict(N,memory=[]))["reason"],"invalid_memory")
 def test_16_invalid_actor(self):
  self.assertEqual(sim(replace(F,actor="fake"),N)["reason"],"invalid_context")
 def test_17_separate_prompts(self):
  self.assertTrue(prompt(A).startswith("Voz sintética: observadora."))
  self.assertTrue(prompt(F).startswith("Voz sintética: curioso."))
 def test_18_fallback_no_recall(self):
  self.assertEqual(resolve(M,"bad")["reflection"]["memory"],None)
 def test_19_liking_not_erased(self):
  self.assertEqual(sim(B,CASES[3][2])["reflection"]["preference"],"likes")
 def test_20_uncertain_need_not_overstated(self):
  c=replace(F,energy="unknown")
  self.assertEqual(sim(c,dict(N,need="unknown",intent="unknown"))["reason"],"validated")

if __name__=="__main__":
 unittest.main()

