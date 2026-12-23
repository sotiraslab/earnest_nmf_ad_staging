
# NOTE: the original code for bootstrap staging does not
# use this specific function.  But for some revisions, I was
# finding I had to keep recopying this function
# So moved to make it more available.
# It should still give the same results as what is defined in
# scripts/5_frequencystaging/develo_staging.R

library(colormap)
library(dplyr)
library(ggplot2)
library(gtools)

bootstrap.staging <- function(binary.df, N=5000, seed=NULL, plot=FALSE) {
  observed.pos <- colSums(binary.df)
  order.regions <- names(sort(observed.pos, decreasing = T))
  
  comparisons <- t(combn(order.regions, 2))
  colnames(comparisons) <- c('A', 'B')
  n.compare <- nrow(comparisons)
  
  
  
  observed.diffs <- as.data.frame(comparisons)
  observed.diffs$Diff <- NA
  for (i in 1:nrow(observed.diffs)) {
    a <- observed.diffs[i, 'A']
    b <- observed.diffs[i, 'B']
    observed.diffs[i, 'Diff'] <- observed.pos[a] - observed.pos[b]
  }
  
  if (! is.null(seed)) {
    set.seed(42)
  }
  
  # Create holder for nulls for all comparisons
  nulls <- matrix(data = NA, nrow = n.compare, ncol = N)
  
  # run
  for (n in 1:N) {
    idx <- sample(1:nrow(binary.df), size = nrow(binary.df), replace = T)
    boot <- binary.df[idx, ]
    boot.pos <- colSums(boot)
    null.pos <- boot.pos - observed.pos
    
    for (i in 1:nrow(comparisons)) {
      a <- comparisons[i, 'A']
      b <- comparisons[i, 'B']
      nulls[i, n] <- null.pos[a] - null.pos[b]
    }
  }
  
  observed.diffs$p <- rowMeans(nulls >= observed.diffs$Diff)
  observed.diffs$p.corrected <- p.adjust(observed.diffs$p, method = 'fdr')
  observed.diffs$log.p.corrected <- -log10(observed.diffs$p.corrected)
  
  # Plot
  p <- NULL
  all.pairs <- as.data.frame(permutations(length(order.regions), 2, order.regions, repeats.allowed = T))
  colnames(all.pairs) <- c('A', 'B')
  
  all.pairs <- left_join(all.pairs, observed.diffs, by=c('A', 'B'))
  all.pairs$Main <- ! is.na(all.pairs$log.p.corrected)
  
  plot.data <- all.pairs %>%
    mutate(plot.p = ifelse(log.p.corrected >= 5, 5, log.p.corrected),
           plot.p = ifelse(plot.p<= -log10(0.05), 0, plot.p),
           plot.p = ifelse(is.na(plot.p), 0, plot.p),
           A = factor(A, levels=rev(order.regions)),
           B = factor(B, levels=order.regions))
  if (plot) {
    
    
    p <- ggplot(data = plot.data, aes(x = B, y = A, fill = plot.p)) +
      geom_tile(linewidth=0.1, color='white') +
      coord_equal() +
      scale_fill_colormap(colormap='viridis') +
      scale_x_discrete(expand=c(0,0)) +
      scale_y_discrete(expand=c(0,0))+
      theme(panel.grid.major = element_blank(),
            panel.grid.minor = element_blank(),
            panel.background = element_rect(fill = "white"),
            axis.text.x = element_text(angle=30, hjust=1),
            text = element_text(size=15)) +
      labs(fill="-log10(p)")
    
    print(p)
  }
  
  # automatically infer stages
  # this should be double checked against the graph/differences
  # but works with many cases I have seen
  first.rows <- observed.diffs %>% group_by(A) %>% filter(row_number()==1) %>% ungroup()
  regions.differ <- first.rows$p.corrected < 0.05
  
  stages <- rep(1, nrow(first.rows) + 1)
  stages[2:length(stages)] <- stages[2:length(stages)] + cumsum(regions.differ)
  names(stages) <- order.regions
  
  # return stuff
  output <- list(
    data = observed.diffs,
    N = N,
    plot = p,
    plot.data = plot.data,
    stages = stages,
    seed = seed
  )
  
  return(output)
}
