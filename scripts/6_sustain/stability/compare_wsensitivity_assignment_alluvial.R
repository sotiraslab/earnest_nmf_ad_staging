
library(colormap)
library(dplyr)
library(mclust)
library(ggalluvial)
library(ggplot2)
library(stringr)
library(tidyr)

ROOT.OUTPUT <- '~/Desktop/atstaging/'

master.path <- file.path(ROOT.OUTPUT, 'filesForR', 'master_with_sustain.csv')
master <- read.csv(master.path)

training <- master %>%
  filter(
    Split == 'TrainingBaseline',
    ControlForStaging == "False",
  ) %>%
  select(Subject, Session)

wsens.path <- file.path(ROOT.OUTPUT, 'filesForR', 'w_sensitivity_assignments.csv')
wsens <- read.csv(wsens.path)

models <- wsens %>%
  select(matches('.*_MLSubtype')) %>%
  colnames() %>%
  str_replace('_MLSubtype', '')

for (model in models) {
  subtype <- str_c(model, '_MLSubtype')
  stage <- str_c(model, '_MLStage')
  valid <- str_c(model, '_SubtypeValid')
  
  wsens[wsens[[valid]] == 0, subtype] = 'NS'
  wsens[wsens[[valid]] == 0, stage] = 0
}

training.wsens <- left_join(training, wsens, b = c('Subject', 'Session'))

# ==== Alluvial of subtypes across W =======

pdata <- training.wsens %>%
  select(Subject, matches('.*_MLSubtype')) %>%
  pivot_longer(-Subject, values_to = 'Subtype') %>%
  mutate(Model = str_replace(name, '_MLSubtype', ''),
         Model = factor(Model, levels=models))

ggplot(pdata, aes(x=Model, stratum=Subtype, alluvium=Subject, fill=Subtype, label=Subtype)) +
  geom_flow(stat = "flow", aes.flow='forward') +
  geom_stratum(width=1/2) +
  theme(axis.text.x = element_text(angle=45, hjust=1))

# ==== Alluvial of stages across W =======

pdata <- training.wsens %>%
  select(Subject, matches('.*_MLStage')) %>%
  pivot_longer(-Subject, values_to = 'Stage') %>%
  mutate(Stage = factor(Stage),
         Model = str_replace(name, '_MLStage', ''),
         Model = factor(Model, levels=models))

ggplot(pdata, aes(x=Model, stratum=Stage, alluvium=Subject, fill=Stage, label=Stage)) +
  geom_flow(stat = "flow", aes.flow='forward') +
  geom_stratum(width=1/2) +
  theme(axis.text.x = element_text(angle=45, hjust=1)) +
  scale_fill_manual(values = c('gray', colormap('YIOrRd', nshades = 11, reverse = T)))

# ==== ARI over subtypes =======

ari <- rep(NA, length(models))
for (i in 1:length(models)) {
  compare <- str_c(models[i], '_MLSubtype')
  ari[i] <- adjustedRandIndex(training.wsens[['training_MLSubtype']], training.wsens[[compare]])
}
  
pdata <- data.frame(model = factor(models, levels=models), ARI = ari)
ggplot(pdata, aes(x=model, y=ARI)) + 
  geom_point() +
  geom_line(group='') +
  coord_cartesian(ylim=c(0, 1.05))+
  theme(axis.text.x = element_text(angle=45, hjust=1))

# ==== ARI over stages =======

ari <- rep(NA, length(models))
for (i in 1:length(models)) {
  compare <- str_c(models[i], '_MLStage')
  ari[i] <- adjustedRandIndex(training.wsens[['training_MLStage']], training.wsens[[compare]])
}

pdata <- data.frame(model = factor(models, levels=models), ARI = ari)
ggplot(pdata, aes(x=model, y=ARI)) + 
  geom_point() +
  geom_line(group='') +
  coord_cartesian(ylim=c(0, 1.05))+
  theme(axis.text.x = element_text(angle=45, hjust=1))
