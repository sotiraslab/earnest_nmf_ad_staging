# === Imports ==========

sh <- suppressPackageStartupMessages

sh(library(colormap))
sh(library(dplyr))
sh(library(ggplot2))
sh(library(ggsignif))
sh(library(gtools))
sh(library(lme4))
sh(library(lubridate))
sh(library(stringr))
sh(library(this.path))
sh(library(tibble))
sh(library(tidyr))


# === Set WD ===========

setwd(this.dir())


# === Required files =========

PATH.DATA <- '~/Desktop/atstaging/filesForR/master_with_nps.csv'

df <- read.csv(PATH.DATA)
nmf.columns <- c(
  'PACParietalSUVR',
  'PACFrontalSUVR',
  'PACSensorimotorSUVR',
  'PACOccipitalSUVR',
  'PTCMedialTemporalSUVR',
  'PTCRightParietalTemporalSUVR',
  'PTCLeftParietalTemporalSUVR',
  'PTCOccipitalSUVR',
  'PTCFrontalSUVR',
  'PTCSensorimotorSUVR',
  'PTCInsularMedialFrontalSUVR'
)

training.bl <- df %>%
  filter(
    Split == 'TrainingBaseline'
  )
training.subs <- unique(training.bl$Subject)

training.long <- df %>%
  filter(
    Subject %in% training.subs
  ) %>%
  drop_na(all_of(nmf.columns))

# === compute uptake in each stage ========

training.long$A1T0 <- rowMeans(
  training.long[, c('PACParietalSUVR', 'PACFrontalSUVR')]
)

training.long$A2T0 <- rowMeans(
  training.long[, c('PACOccipitalSUVR', 'PACSensorimotorSUVR')]
)

training.long$A2T1 <- training.long$PTCMedialTemporalSUVR

training.long$A2T2 <- rowMeans(
  training.long[, c('PTCRightParietalTemporalSUVR', 'PTCLeftParietalTemporalSUVR')]
)

training.long$A2T3 <- training.long$PTCOccipitalSUVR

training.long$A2T4 <- rowMeans(
  training.long[, c('PTCFrontalSUVR',
                    'PTCSensorimotorSUVR',
                    'PTCInsularMedialFrontalSUVR')]
)

stage.region.cols <- c('A1T0', 'A2T0', 'A2T1', 'A2T2', 'A2T3', 'A2T4')

# ==== longitudinal change in uptake ========

for (y in stage.region.cols) {
  long.data <- training.long %>%
    select(Subject, TauAmyloidMeanDate, Age, !!sym(y), Stage) %>%
    group_by(Subject) %>%
    filter(n() >= 2) %>%
    mutate(DeltaDate = as.numeric(difftime(TauAmyloidMeanDate, first(TauAmyloidMeanDate), units='days')) / 365.25,
           LongAge = Age + DeltaDate)
  
  fml <- as.formula(sprintf('%s ~ DeltaDate + (1+DeltaDate|Subject)', y))
  m <- lmer(fml, data = long.data)
  new.name <- paste(y, '.Predicted', sep='')
  long.data[[new.name]] <- predict(m, long.data)
  
  coefs <- coef(m)$Subject %>%
    select(DeltaDate) %>%
    rownames_to_column(var="Subject")
  new.name <- paste(y, '.Slope', sep='')
  colnames(coefs) <- c('Subject', new.name)
  
  training.bl <- left_join(training.bl, coefs, by = 'Subject')
}

# # ---- statistics vs stage 0 ------

compare.stages <- c('A1T0', 'A2T0', 'A2T1', 'A2T2', 'A2T3', 'A2T4')
compare.regions <- paste(stage.region.cols, '.Slope', sep='')
n.tests <- length(compare.stages) * length(compare.regions)
t.data.vs.0 <- data.frame(StageA = rep('A0T0', n.tests),
                          StageB = rep(NA, n.tests),
                          Region = rep(NA, n.tests),
                          tval = rep(NA, n.tests),
                          pval = rep(NA, n.tests))

for (i in seq_along(compare.stages)) {
  stage <- compare.stages[i]
  x.data <- filter(training.bl, Stage == 'A0T0')
  y.data <- filter(training.bl, Stage == stage)
  
  for (j in seq_along(compare.regions)) {
    region <- compare.regions[j]
    x <- x.data[[region]]
    y <- y.data[[region]]
    comparison <- t.test(x, y, alternative = 'less')
    
    row <- (i-1) * length(compare.regions) + j
    t.data.vs.0[row, 'StageB'] <- stage
    t.data.vs.0[row, 'Region'] <- region
    t.data.vs.0[row, 'tval'] <- comparison$statistic
    t.data.vs.0[row, 'pval'] <- comparison$p.value
  }
}

# # ---- statistics vs stage previous ------
# 
compare.stages <- c('A1T0', 'A2T0', 'A2T1', 'A2T2', 'A2T3', 'A2T4')
compare.regions <- paste(stage.region.cols, '.Slope', sep='')
n.tests <- (length(compare.stages) - 1) * length(compare.regions)
t.data.vs.prev <- data.frame(StageA = rep(NA, n.tests),
                             StageB = rep(NA, n.tests),
                             Region = rep(NA, n.tests),
                             tval = rep(NA, n.tests),
                             pval = rep(NA, n.tests))

for (i in 2:length(compare.stages)) {
  stageB <- compare.stages[i]
  stageA <- compare.stages[i-1]
  x.data <- filter(training.bl, Stage == stageA)
  y.data <- filter(training.bl, Stage == stageB)
  
  for (j in seq_along(compare.regions)) {
    region <- compare.regions[j]
    x <- x.data[[region]]
    y <- y.data[[region]]
    comparison <- t.test(x, y, alternative = 'less')
    
    row <- (i-2) * length(compare.regions) + j
    t.data.vs.prev[row, 'StageA'] <- stageA
    t.data.vs.prev[row, 'StageB'] <- stageB
    t.data.vs.prev[row, 'Region'] <- region
    t.data.vs.prev[row, 'tval'] <- comparison$statistic
    t.data.vs.prev[row, 'pval'] <- comparison$p.value
  }
}

# ========

t.data.all <- rbind(t.data.vs.prev, t.data.vs.0) %>%
  mutate(pval.correct = p.adjust(pval, method = 'fdr'),
         annotation = cut(
           pval.correct,
           breaks = c(0, 0.001, 0.01, 0.05, Inf),
           labels = c('***', "**", "*", ""),
           include.lowest = T),
         Region = str_replace_all(Region, '.Slope', ''),
  )

# ==== plot ========

# panel for each stage
# bar for each PTC

# plot loop
stages <- c('A0T0', 'A1T0', 'A2T0', 'A2T1', 'A2T2', 'A2T3', 'A2T4')
plot.columns <- paste(stage.region.cols, '.Slope', sep='')
colors <- list(A0T0 = 'white',
               A1T0 = '#5fabf7',
               A2T0 = '#1f4ad8',
               A2T1 = '#fee187',
               A2T2 = '#feab49',
               A2T3 = '#fc5b2e',
               A2T4 = '#d41020',
               NS = '#A661C9')

example <- plot.columns[1]
for (stage in stages) {
  n.stage <- sum(training.bl$Stage == stage & !is.na(training.bl[[example]]))
  plot.data <- training.bl %>%
    filter(Stage == stage & !is.na(training.bl[[example]])) %>%
    select(all_of(plot.columns)) %>%
    pivot_longer(everything(), names_to = 'Region', values_to = 'SUVRChange') %>%
    mutate(Region = str_replace_all(Region, '.Slope', ''),
           Region = factor(Region, levels = stage.region.cols))
  
  # get means by group
  n.categories <- length(unique(plot.data$Region))
  means <- group_by(plot.data, Region) %>%
    summarise(Mean = mean(SUVRChange, na.rm=T)) %>%
    mutate(x=seq(0.5, by=1, length.out=n.categories),
           xend=seq(1.5, by=1, length.out=n.categories))
  
  
  # draw
  p <- ggplot(data = plot.data, aes(x = Region, y = SUVRChange, fill = Region)) +
    geom_point(position = position_jitter(width = 0.2, seed=42), shape=21, size=3) +
    scale_fill_manual(values = colors) +
    geom_segment(data=means, aes(x=x, xend=xend, y=Mean, yend=Mean),
                 color='black', linewidth=1) +
    theme_light() +
    theme(axis.text.x = element_text(angle = 45, hjust = 1),
          text = element_text(size = 14),
          legend.position = 'none') +
    ylab('Change (SUVR/y)') +
    ggtitle(sprintf('Stage %s Individuals (n=%s)', stage, n.stage)) +
    coord_cartesian(ylim = c(-0.08, .3), expand = F) +
    xlab('ROI')
  
  # add stats
  # if (stage != 'A0T0') {
  #   stats <- t.data.all %>%
  #     filter(StageB == stage & StageA == 'A0T0')
  #   means$annotation <- stats$annotation
  #   means$y <- -0.06
  #   p <- p +
  #     geom_text(data = means,
  #               aes(x = Region, y = y, label = annotation),
  #               size = 10,
  #               color = 'blue')
  # }
  
  if (stage  %in% c('A1T0', 'A2T0', 'A2T1', 'A2T2', 'A2T3', 'A2T4')) {
    current.index <- which(stages == stage)
    prev.index <- current.index - 1
    stats <- t.data.all %>%
      filter(StageB == stage & StageA == stages[prev.index])
    means$annotation <- stats$annotation
    means$y <- -0.06
    p <- p +
      geom_text(data = means,
                aes(x = Region, y = y, label = annotation),
                size = 10,
                color = 'red')
  }
  
  print(p)
  
  # ggsave(sprintf('tau_change_stage_%s.png', stage), width = 6, height = 6)
  
}