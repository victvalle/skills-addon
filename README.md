# Reusable Skill System (Godot 4.7)

Núcleo resource-based para compor skills e passivas reutilizáveis com **Composition** e **Strategy**, sem impor APIs de combate, saúde ou atributos ao projeto consumidor.

## O que é núcleo e o que é exemplo

`addons/skill_system/` contém somente as abstrações genéricas:

- `SkillDefinition`: compõe uma sequência ordenada de `SkillAction`.
- `PassiveDefinition`: compõe `PassiveStrategy` reversíveis, com rollback na falha.
- `SkillComponent`: catálogo por ator, execução, cooldowns e ciclo de vida das passivas.
- `SkillContext`: contexto comum com `source`, `target` e `payload`.
- `SkillAction` e `PassiveStrategy`: pontos de extensão para as estratégias do consumidor.

`examples/` contém estratégias concretas e conteúdo didático, não dependências do addon. `ExampleDamageAction` requer que o alvo implemente `take_damage(amount)`, `ExampleHealAction` requer `heal(amount)`, e `ExampleAttributeBonusStrategy` requer `set_attribute_modifier(token, attribute, amount)` e `remove_attribute_modifier(token, attribute)` na fonte. O `ExampleCombatant` implementa esses contratos apenas para demonstração. Adapte ou substitua essas estratégias conforme as APIs do seu jogo.

## Instalação

Copie apenas `addons/skill_system/` para o projeto Godot consumidor e ative **Project > Project Settings > Plugins > Reusable Skill System**. Adicione um `SkillComponent` ao nó do ator e configure suas listas de skills/passivas. O componente também pode ser instanciado via script sem ativar o plugin.

Para usar os recursos `.tres` da demonstração, copie também `examples/` e adapte o ator/contratos conforme necessário. Os `.tres` de exemplo referenciam classes/scripts em `examples/` e não fazem parte das dependências do núcleo.

## Criar estratégias do consumidor

Uma ação implementa `SkillAction.execute(context) -> bool`. Por exemplo, uma ação específica do jogo poderia chamar o sistema de habilidades do ator, criar um projétil ou aplicar um status — o addon não decide qual API deve existir.

Uma passiva implementa `PassiveStrategy.activate(context, token) -> bool` e `deactivate(context, token)`. Use o `token` recebido para identificar apenas os efeitos aplicados por aquela ativação e removê-los ao desativar; isso evita interferir em valores base e em outras passivas.

Crie `SkillDefinition` em **New Resource** e configure `skill_id`, `display_name`, `cooldown` e a lista ordenada `actions`. Crie `PassiveDefinition` e configure `passive_id`, `display_name` e a lista `strategies`. Ambos são recursos compartilháveis; cooldowns e ativações ficam no `SkillComponent` de cada ator.

A skill inicia cooldown somente se todas as ações executarem com sucesso. Ações executam em ordem; se uma ação posterior falhar, efeitos de ações anteriores não são automaticamente revertidos. Estratégias de passiva executam em ordem e, se alguma falhar, as já ativadas são desfeitas na ordem inversa. Ao desativar uma passiva, as estratégias são desfeitas na ordem inversa.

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

O `payload` é um `Dictionary` livre disponível às estratégias por `SkillContext`. Os exemplos de skills/passivas estão em `examples/resources/skills/` e `examples/resources/passives/`.

## Testes

Com Godot 4.7 instalado, na raiz deste projeto:

```sh
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/test_skill_system.gd
```

O teste usa o conteúdo em `examples/` e valida dano/cura, cooldown, aplicação/remoção de passivas e composição de múltiplas estratégias.
