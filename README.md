# Reusable Skill System (Godot 4.7)

Addon resource-based para compor skills e passives reutilizáveis com os padrões **Composition** e **Strategy**. Cada ator recebe seu próprio `SkillComponent`; definições e estratégias podem ser compartilhadas como recursos `.tres` sem compartilhar cooldowns nem estado de ativação.

## Instalação

1. Copie `addons/skill_system/` para seu projeto Godot.
2. Ative **Project > Project Settings > Plugins > Reusable Skill System**.
3. Adicione `SkillComponent` ao nó do ator e configure suas listas de skills/passives.
4. Para passivas de atributos, adicione também um nó `SkillStats` filho do ator.

O projeto de exemplo ativa o plugin automaticamente. O addon também pode ser usado por scripts sem ativar o plugin; os scripts ficam em `res://addons/skill_system/`.

## Criar recursos

Crie um `SkillDefinition` em **New Resource** e defina `skill_id`, `display_name`, `cooldown` e a lista ordenada `actions`. Cada ação é uma estratégia `SkillAction`; o addon inclui `DamageAction` e `HealAction`. Um `DamageAction` envia `take_damage(amount)` ao alvo e um `HealAction` envia `heal(amount)`. Assim, o ator alvo implementa apenas os métodos que a ação utilizada requer.

Para uma passiva, crie `PassiveDefinition` e adicione estratégias à lista `strategies`. `StatModifierStrategy` ajusta um atributo do nó `SkillStats` indicado por `stats_path` (por padrão, filho direto chamado `SkillStats`). Os modificadores são identificados por tokens únicos e removidos ao desativar a passiva, sem sobrescrever valor base ou modificadores de outras passivas.

Uma ação de skill falha se não encontrar o alvo/método esperado. O skill só inicia cooldown depois que todas as ações tiverem sucesso. As ações executam na ordem configurada; ações anteriores não são revertidas se uma ação posterior falhar. Passivas aplicam as estratégias em ordem; em caso de falha, as estratégias já ativadas são desfeitas na ordem inversa.

## Usar em código

```gdscript
@onready var skill_component: Node = $SkillComponent

func attack(target: Node) -> void:
	if not skill_component.cast(&"power_strike", target):
		print("Skill indisponível")

func learn(skill: SkillDefinition) -> void:
	skill_component.add_skill(skill)

func unlock(passive: PassiveDefinition) -> void:
	skill_component.add_passive(passive)

func forget_passive(passive_id: StringName) -> void:
	skill_component.remove_passive(passive_id)
```

API principal:

- `cast(skill_id, target = null, payload = {}) -> bool`
- `get_skill(skill_id) -> SkillDefinition`
- `add_skill(definition) -> bool` / `remove_skill(skill_id) -> bool`
- `is_on_cooldown(skill_id) -> bool` / `get_remaining_cooldown(skill_id) -> float`
- `add_passive(definition) -> bool` / `remove_passive(passive_id) -> bool`
- `SkillStats.get_stat(stat) -> float` / `set_base_stat(stat, value)`

`payload` é um `Dictionary` livre disponível em `SkillContext` para estratégias customizadas. Implemente `SkillAction.execute(context)` ou `PassiveStrategy.activate(context, token)` e `deactivate(context, token)` para adicionar comportamentos. `SkillContext` expõe `source`, `target` e `payload`.

## Testes

Com Godot 4.7 instalado, na raiz deste projeto:

```sh
godot --headless --path . --editor --quit

godot --headless --path . --script res://tests/test_skill_system.gd
```

O teste valida skills de dano/cura, cooldown, aplicação e remoção de passiva.
