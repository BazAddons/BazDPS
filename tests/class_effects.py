"""Synthetic transitions for selected class mechanics. No spell selection here."""


class ClassEffects:
    def __init__(self, lua, state, case, expires, ticks):
        self.lua, self.state, self.case = lua, state, case
        self.expires, self.ticks = expires, ticks
        self.maelstrom = 0
        self.hawks = []
        self.trance = 0
        state.maxMana = case["mana"]

    def stacks(self, label):
        aura = self.state.auras[label]
        return (aura.applications or 1) if aura is not None else 0

    def set(self, key, count, duration=0):
        if not count:
            self.state.auras[key] = None
            self.expires.pop(key, None)
            self.ticks.pop(key, None)
            return
        self.expires[key] = self.state.time + duration
        self.state.auras[key] = self.lua.table(applications=count, expirationTime=self.expires[key])

    def prepare(self, spells):
        for key, spell in spells.items():
            label = spell["name"]
            if label == "Starfire":
                self.state.spells[key].cast = 2 if self.stacks("Eclipse") else spell["cast"]
            elif label in ("Lightning Bolt", "Chain Lightning"):
                self.state.spells[key].cast = 0 if self.stacks("Maelstrom Weapon")==5 else spell["cast"]
            elif label == "Shadow Bolt":
                self.state.spells[key].cast = 0 if self.stacks("Shadow Trance") else spell["cast"]

    def swing(self, due):
        if self.case["expected"]=="Enhancement":
            self.maelstrom = min(5, self.maelstrom+1)
            self.set("Maelstrom Weapon", self.maelstrom, 30)
        multiplier = 1
        for key, boost in (("Slice and Dice",1.3),("Blade Flurry",1.2),("Seal of Command",1.25)):
            if due <= self.expires.get(key,-1):
                multiplier *= boost
        return multiplier * self.cleave()

    def cleave(self):
        return 2 if self.case["targets"]>1 and self.stacks("Blade Flurry") else 1

    def damage(self, spell, periodic):
        label = spell["name"]
        if label=="Rupture":
            return 0, 1.4
        if label=="Incinerate" and self.stacks("Immolate"):
            return 0, 1.25
        if label=="Lacerate" and not periodic:
            return 32*self.stacks("Lacerate"), 1
        return 0, self.cleave()

    def complete(self, label):
        if label=="Searing Pain":
            self.set("Demonic Brand",1,12)
        elif label=="Wrath":
            self.set("Eclipse",2,15)
        elif label=="Starfire":
            self.set("Eclipse",max(0,self.stacks("Eclipse")-1),15)
        elif label in ("Lightning Bolt","Chain Lightning"):
            self.maelstrom=0
            self.set("Maelstrom Weapon",0)
        elif label=="Conflagrate":
            self.set("Immolate",0)
        elif label=="Wrack":
            self.trance+=1
            if self.trance%2==0:
                self.set("Shadow Trance",1,10)
        elif label=="Shadow Bolt":
            self.set("Shadow Trance",0)
        elif label=="Shadow Word: Death":
            self.state.hp=max(1,self.state.hp-30)
        elif label=="Summon Hawk":
            self.hawks=[t for t in self.hawks if t>self.state.time]+[self.state.time+18]
            self.hawks=self.hawks[-2:]
            self.set("Summon Hawk",len(self.hawks),min(self.hawks)-self.state.time)
