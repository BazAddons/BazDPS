"""Controlled Mage proc scenarios for the shared simulation driver."""
from collections import Counter


class MageEffects:
    def __init__(self, lua, state, case, expires):
        self.lua, self.state, self.case, self.expires = lua, state, case, expires
        self.counts = Counter()
        self.plan = case["mage"]
        state.maxMana = case["mana"]

    def stacks(self, key):
        aura = self.state.auras[key]
        return aura.applications if aura is not None else 0

    def set(self, key, count, duration=0):
        if not count:
            self.state.auras[key] = None
            self.expires.pop(key, None)
            return
        end = self.state.time + duration
        self.expires[key] = end
        self.state.auras[key] = self.lua.table(applications=count, expirationTime=end)

    def prepare(self, spells):
        for key, spell in spells.items():
            data = self.state.spells[key]
            name = spell["name"]
            if name == "Arcane Blast":
                data.cost = spell["cost"] * (1 + self.stacks(name))
            elif name == "Pyroblast":
                data.cast = spell["cast"] - 1.5 * self.stacks("Heating Up")
            elif name == "Arcane Missiles":
                speed = 2 if self.stacks("Missile Barrage") else 1
                data.cast, data.interval = spell["cast"] / speed, spell["interval"] / speed

    def damage(self, spell, periodic):
        label = spell["name"]
        bonus = self.stacks("Arcane Blast") * .12 * self.case["intellect"]
        if label == "Arcane Wrath":
            bonus += .05 * self.case["mana"]
        factor = 1
        if label == "Ice Lance" and self.stacks("Fingers of Frost"):
            factor = 4
        if label in ("Fireball", "Fire Blast", "Scorch", "Frostfire Bolt", "Pyroblast"):
            factor *= 1 + .03 * self.stacks("Fire Vulnerability")
        return bonus, factor

    def complete(self, label):
        self.counts[label] += 1
        if label == "Arcane Blast":
            duration = self.expires.get(label, self.state.time + 18) - self.state.time
            self.set(label, min(4, self.stacks(label) + 1), duration)
            if self.counts[label] % 3 == 0:
                self.set("Missile Barrage", 1, 12)
        elif label == "Arcane Missiles":
            self.set("Missile Barrage", 0)
        elif label == "Pyroblast":
            self.set("Heating Up", 0)
        elif label == "Scorch":
            self.set("Fire Vulnerability", min(5, self.stacks("Fire Vulnerability") + 1), 30)
        elif label == "Cone of Cold":
            self.set("Winter's Chill", 0)
        if label == "Fire Blast" or (label in ("Frostfire Bolt", "Scorch", "Fireball") and self.counts[label] % 4 == 0):
            self.set("Heating Up", min(3, self.stacks("Heating Up") + 1), 20)
        if self.plan == "frost" and label in ("Ice Lance", "Frostbolt"):
            self.set("Fingers of Frost", max(0, self.stacks("Fingers of Frost") - 1), 12)
            if label == "Frostbolt":
                self.set("Winter's Chill", min(5, self.stacks("Winter's Chill") + 1), 15)
                if self.counts[label] % 4 == 0:
                    self.set("Fingers of Frost", 2, 12)
