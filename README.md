# Reusable Skill System (Godot 4.7)

Núcleo resource-based para compor skills e passivas reutilizáveis com **Composition** e **Strategy**, sem impor APIs de combate, saúde ou atributos ao projeto consumidor.

## O que é núcleo e o que é exemplo

`addons/skill_system/` contém somente as abstrações genéricas:

- `SkillDefinition`: metadados, cooldown, composição de ações e referência para uma configuração de cast.
- `SkillCastDefinition`: estratégia plugável de cast; `InstantSkillCast` e `ChannelSkillCast` são os tipos incluídos.
- `PassiveDefinition`: compõe `PassiveStrategy` reversíveis, com rollback na falha.
- `SkillComponent`: catálogo por ator, execução, cooldowns e ciclo de vida das passivas.
- `SkillExecution`: runtime por ativação de channel, com tempo, ticks, cancelamento e estado.
- `SkillContext`: contexto comum com `source`, `target` e `payload`.
- `SkillAction` e `PassiveStrategy`: pontos de extensão para as estratégias do consumidor.

`examples/` contém estratégias concretas e conteúdo didático, não dependências do addon. `ExampleDamageAction` requer que o alvo implemente `take_damage(amount)`, `ExampleHealAction` requer `heal(amount)`, e `ExampleAttributeBonusStrategy` requer `set_attribute_modifier(token, attribute, amount)` e `remove_attribute_modifier(token, attribute)` na fonte. O `ExampleCombatant` implementa esses contratos apenas para demonstração. Adapte ou substitua essas estratégias conforme as APIs do seu jogo.

## Instalação

Copie apenas `addons/skill_system/` para o projeto Godot consumidor e ative **Project > Project Settings > Plugins > Reusable Skill System**. Adicione um `SkillComponent` ao nó do ator e configure suas listas de skills/passivas. O componente também pode ser instanciado via script sem ativar o plugin.

Para usar os recursos `.tres` da demonstração, copie também `examples/` e adapte o ator/contratos conforme necessário. Os `.tres` de exemplo referenciam classes/scripts em `examples/` e não fazem parte das dependências do núcleo.

## Criar estratégias do consumidor

Uma ação instantânea implementa `SkillAction.execute(context) -> bool`. Para uma ação de channel, sobrescreva os hooks necessários: `begin(context) -> bool`, `tick(context, elapsed, delta) -> bool`, `finish(context)` e `cancel(context)`. A estratégia decide o que acontece em cada tick; o runtime agenda os intervalos. Cada ativação usa duplicatas runtime das estratégias, mantendo os recursos `.tres` compartilhados sem estado de execução.

Uma passiva implementa `PassiveStrategy.activate(context, token) -> bool` e `deactivate(context, token)`. Use o `token` recebido para identificar apenas os efeitos aplicados por aquela ativação e removê-los ao desativar; isso evita interferir em valores base e em outras passivas.

Crie `SkillDefinition` em **New Resource** e configure `skill_id`, `display_name`, `cooldown`, `actions` e `cast`. O cast é um recurso separado: use `InstantSkillCast` para a execução instantânea padrão ou `ChannelSkillCast` e configure `duration`, `tick_interval` e `tick_on_start`. Esses campos existem somente na configuração de channel, não nas skills instantâneas. Novos tipos podem derivar de `SkillCastDefinition` para adicionar suas próprias opções; implemente `execute_instant()` para dar suporte a `cast()` e/ou `create_execution()` para dar suporte a `start_skill()`. Assim, novas modalidades não ampliam a lista de propriedades de `SkillDefinition`.

O channel não executa um tick inicial por padrão; ticks regulares começam em `tick_interval`, e todos os ticks vencidos são processados ao atualizar, mesmo se um frame demorar. A duração é limitada exatamente, sem tick final extra quando o intervalo não divide a duração.

`cooldown_policy` controla quando começa o cooldown: `ON_START` (início), `ON_SUCCESS` (skill instantânea bem-sucedida ou channel concluído com sucesso), `ON_FINISH` (conclusão, cancelamento ou falha) ou `ON_START_AND_FINISH` (no começo e renovado no término). Para skills instantâneas, `ON_START` aplica antes de executar; `ON_SUCCESS` aplica após sucesso completo e também se uma ação posterior falhar depois de uma ou mais ações terem retornado sucesso; nesse caso `cast()` retorna `false`, mas o cooldown evita que efeitos parciais fiquem sem custo. `ON_FINISH` também aplica em falha. Para channels, `ON_SUCCESS` não aplica cooldown ao cancelar/interromper. Criar um channel enquanto outro da mesma skill está ativo é rejeitado.

Cooldowns também podem ser controlados sem executar a skill: `apply_cooldown(skill_id)` usa a duração configurada na definição; `set_cooldown(skill_id, seconds)` define um tempo específico ou limpa o timer com valor não positivo. `set_cooldown_paused(skill_id, true/false)` pausa/retoma a contagem de um cooldown ativo sem pausar execuções. A pausa afeta apenas o avanço automático/manual do timer; reduções explícitas continuam funcionando. Ao limpar/expirar um cooldown ou remover a skill, o estado de pausa também é limpo.

Por padrão, `SkillComponent` avança cooldowns e execuções automaticamente em `_process` (`UpdateMode.AUTOMATIC`). Para controlar o tempo manualmente (por exemplo, em simulação pausada ou passo fixo), defina `update_mode` como `UpdateMode.MANUAL`; então `_process` deixa de avançar o componente e você controla o tempo chamando `advance(delta)`. A chamada é ignorada com aviso se o modo não for manual. Configure o modo antes da atualização e chame `advance` uma única vez por passo de simulação.

Crie `PassiveDefinition` e configure `passive_id`, `display_name` e a lista `strategies`. Definições e configurações de cast são recursos compartilháveis; cooldowns, strategy runtime e ativações ficam nas instâncias do ator/execução.

Ações instantâneas executam em ordem. Se uma ação posterior falhar depois de uma anterior ter retornado sucesso, o efeito anterior não é revertido e o cooldown `ON_SUCCESS` ainda é aplicado; `cast()` informa a falha retornando `false`. Se a primeira ação falhar, nenhum cooldown `ON_SUCCESS` é aplicado. Uma ação deve retornar `false` antes de produzir efeitos que não possa reverter, pois o addon não consegue desfazer efeitos arbitrários do consumidor. Estratégias de passiva executam em ordem e, se alguma falhar, as já ativadas são desfeitas na ordem inversa. Ao desativar uma passiva, as estratégias são desfeitas na ordem inversa.

## Usar em código

```gdscript
@onready var skill_component: SkillComponent = $SkillComponent

func attack(target: Node) -> void:
	if not skill_component.cast(&"power_strike", target):
		print("Skill indisponível")

func _ready() -> void:
	# Opcional: selecione o avanço manual para controlar o tempo explicitamente.
	skill_component.update_mode = SkillComponent.UpdateMode.MANUAL

func _physics_process(delta: float) -> void:
	if skill_component.update_mode == SkillComponent.UpdateMode.MANUAL:
		skill_component.advance(delta)

func channel(target: Node) -> void:
	var execution: SkillExecution = skill_component.start_skill(&"arcane_channel", target)
	if execution == null:
		return
	execution.ticked.connect(_on_channel_tick)
	execution.completed.connect(_on_channel_completed)

func interrupt_channel() -> void:
	skill_component.cancel_skill(&"arcane_channel")

func _on_channel_tick(tick_index: int, elapsed: float) -> void:
	print("Tick %d em %.2fs" % [tick_index, elapsed])

func _on_channel_completed() -> void:
	print("Channel concluído")

func learn(skill: SkillDefinition) -> void:
	skill_component.add_skill(skill)

func unlock(passive: PassiveDefinition) -> void:
	skill_component.add_passive(passive)

func forget_passive(passive_id: StringName) -> void:
	skill_component.remove_passive(passive_id)
```

API principal:

- `cast(skill_id, target = null, payload = {}) -> bool` para casts instantâneos
- `start_skill(skill_id, target = null, payload = {}) -> SkillExecution` para casts com runtime, ou `null` se não puder começar
- `update_mode: UpdateMode` seleciona `AUTOMATIC` (padrão) ou `MANUAL`
- `advance(delta) -> void` avança cooldowns e execuções; requer `update_mode = UpdateMode.MANUAL`
- `cancel_execution(execution) -> bool` / `cancel_skill(skill_id) -> int`
- `get_active_executions(skill_id = "") -> Array[SkillExecution]`
- `get_skill(skill_id) -> SkillDefinition`
- `add_skill(definition) -> bool` / `remove_skill(skill_id) -> bool`
- `is_on_cooldown(skill_id) -> bool` / `get_remaining_cooldown(skill_id) -> float`
- `apply_cooldown(skill_id) -> bool` aplica o cooldown configurado sem executar a skill
- `set_cooldown(skill_id, seconds) -> bool` define o tempo restante ou limpa o cooldown se `seconds <= 0`
- `set_cooldown_paused(skill_id, paused) -> bool` pausa/retoma um cooldown ativo; `is_cooldown_paused(skill_id) -> bool` consulta o estado
- `reduce_cooldown(skill_id, seconds) -> bool` reduz um cooldown sem avançar execuções
- `reduce_cooldowns(seconds) -> int` reduz todos os cooldowns controlados pelo addon e retorna quantos foram afetados
- `add_passive(definition) -> bool` / `remove_passive(passive_id) -> bool`

O `payload` é um `Dictionary` livre disponível às estratégias por `SkillContext`. `SkillExecution` emite `ticked`, `completed`, `cancelled`, `failed` e `finished`; `SkillComponent` emite `execution_started`, `execution_ticked`, `execution_completed`, `execution_cancelled`, `execution_failed` e `execution_finished`, incluindo o ID da skill. `cast()` executa um cast instantâneo sem retornar o handle; use `start_skill()` para obter o runtime e observar sinais em qualquer cast que crie execução. Remover uma skill ou tirar o componente da árvore cancela suas execuções ativas. Os exemplos de skills/passivas estão em `examples/resources/skills/` e `examples/resources/passives/`, incluindo `Arcane Channel`.

## Testes

Com Godot 4.7 instalado, na raiz deste projeto:

```sh
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/test_skill_system.gd
```

O teste usa o conteúdo em `examples/` e valida dano/cura, cooldown, passivas compostas, ticks, duração, cancelamento, políticas de cooldown e isolamento runtime de estratégias compartilhadas.
