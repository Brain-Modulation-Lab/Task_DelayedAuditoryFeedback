% compare timing of event types
%     -specificially intended for looking at the latency distrubutions of disfluencies within a sentence compared to other words


% paths = set_paths_daf(); load([paths.results, filesep, 'resp_all_subjects_hg.mat'],'subs') % load data


delays_included = {0 50 228}; 
spec = {...
    {},         {{'type','sld_repetition'},{'delay',delays_included}},  {};...
    {},         {{'type','slowing'},{'delay',delays_included}},      {};...
    {},         {{'type','distortion'},{'delay',delays_included}},      {};...
    {},         {{'type','word'},{'delay',delays_included}},                {};...
    };

op.spec = table(spec(:,1), spec(:,2), spec(:,3),'Variablename',{'name','spec','color'}); 

op.var_to_plot = 'trial_speech_latency'; 


op.show_histogram = 0;

op.show_barplot = 1; 
    op.bar_show_label_pairwise_significance = 0; 

[hist_stats, op_out, anova_stats] = plot_event_timing(subs, op); 

function [hist_stats, op_out, anova_stats] = plot_event_timing(subs, op)
% PLOT_EVENT_TIMING Extracts event properties from subs tables, computes summary
% statistics, runs an optional ANOVA + pairwise t-tests, and plots overlaid histograms
% and/or barplots with optional significance brackets.
%
% Syntax:
%   [hist_stats, op_out, anova_stats] = plot_event_timing(subs, op)
%
% Inputs:
%   subs - Subject table containing event timing metadata tables (e.g., in subs.speech).
%   op   - Struct containing configurable parameters:
%          .resptab_varname    - Variable in subs holding event table (default 'speech')
%          .var_to_plot        - Column name in event table to extract & plot (e.g. 'trial_speech_latency')
%          .spec               - Table/struct/cell defining event groups to compare:
%                                .name  - Group label override (if empty, auto-generated from spec)
%                                .spec  - Cell array of criteria, e.g. {{'type','sld_repetition'},{'delay',{0 228}}}
%                                .color - Custom RGB/[R G B] or string color (if empty, uses hist_colors)
%          .show_histogram     - 1/true to plot overlaid histogram figure, 0/false otherwise (default true)
%          .show_barplot       - 1/true to plot barplot with SEM ebars and significance brackets, 0/false otherwise (default true)
%          .bar_show_label_pairwise_significance - 1/true to draw pairwise significance brackets/labels on bar plot (default true)
%          .do_anova           - 1/true to run & print one-way ANOVA across groups, 0/false otherwise (default true)
%          .hist_colors        - Default colormap string or N x 3 RGB matrix (default 'lines')
%          .normalization      - Histogram normalization algorithm (default 'probability')
%          .nbins              - Number of histogram bins (default [] -> auto-calculated)
%          .bin_width          - Width of histogram bins (default [] -> auto-calculated)
%          .face_alpha         - Transparency of histogram bars (default 0.40)
%          .edge_color         - Bar outline color: 'none', 'auto', or RGB vector (default 'none')
%          .bar_linewidth      - Line width for bar borders in barplot (default 1.5)
%          .errorbar_linewidth - Line width for SEM error bars in barplot (default 2.0)
%          .xtick_fontsize     - Font size for X-tick labels in barplot (default 11.5)
%          .newfig             - 1 to create new figure window(s), 0 otherwise (default 1)
%
% Outputs:
%   hist_stats  - Expanded summary table for each group (name, spec, color, n_events, mean, std, sem, median, values, sub_inds, row_inds)
%   op_out      - Options struct with defaults populated
%   anova_stats - Output struct containing ANOVA results and pairwise t-test p-values

%% 1. Default Parameters & Validation
if nargin < 2 || isempty(op)
    op = struct();
end

field_default('op', 'resptab_varname', 'speech');
field_default('op', 'var_to_plot', 'trial_speech_latency');
field_default('op', 'show_histogram', true);
field_default('op', 'show_barplot', true);
field_default('op', 'bar_show_label_pairwise_significance', true);
field_default('op', 'do_anova', true);
field_default('op', 'hist_colors', 'lines');
field_default('op', 'normalization', 'probability');
field_default('op', 'nbins', []);
field_default('op', 'bin_width', []);
field_default('op', 'face_alpha', 0.40);
field_default('op', 'edge_color', 'none');
field_default('op', 'bar_linewidth', 1.5);
field_default('op', 'errorbar_linewidth', 2.0);
field_default('op', 'xtick_fontsize', 11.5);
field_default('op', 'newfig', 1);

varname = op.resptab_varname;
var_plot = op.var_to_plot;

if ~ismember(varname, subs.Properties.VariableNames)
    error('plot_event_timing:MissingSubsVar', ...
        'Variable "%s" not found in subs table.', varname);
end

%% 2. Parse and Standardize Group Specifications (op.spec)
if ~isfield(op, 'spec') || isempty(op.spec)
    all_avail_types = {};
    for isub = 1:height(subs)
        ev_tbl = subs.(varname){isub};
        if ~isempty(ev_tbl) && istable(ev_tbl) && ismember('type', ev_tbl.Properties.VariableNames)
            all_avail_types = [all_avail_types; cellstr(string(ev_tbl.type))]; %#ok<AGROW>
        end
    end
    all_avail_types = unique(all_avail_types, 'stable');
    
    n_types = length(all_avail_types);
    names_col = cell(n_types, 1);
    specs_col = cell(n_types, 1);
    colors_col = cell(n_types, 1);
    for k = 1:n_types
        specs_col{k} = {{'type', all_avail_types{k}}};
    end
    op.spec = table(names_col, specs_col, colors_col, 'VariableNames', {'name', 'spec', 'color'});
end

if istable(op.spec)
    raw_names  = op.spec.name;
    raw_specs  = op.spec.spec;
    raw_colors = op.spec.color;
elseif isstruct(op.spec)
    raw_names  = {op.spec.name}';
    raw_specs  = {op.spec.spec}';
    raw_colors = {op.spec.color}';
elseif iscell(op.spec)
    raw_names  = op.spec(:, 1);
    raw_specs  = op.spec(:, 2);
    raw_colors = op.spec(:, 3);
else
    error('plot_event_timing:InvalidSpecFormat', ...
        'op.spec must be a table, struct, or cell array.');
end

ngroups = length(raw_specs);
group_base_names      = cell(ngroups, 1);
group_multiline_names = cell(ngroups, 1);

for igroup = 1:ngroups
    user_name = raw_names{igroup};
    if iscell(user_name) && ~isempty(user_name)
        user_name = user_name{1};
    end
    
    if ~isempty(user_name) && (ischar(user_name) || isstring(user_name)) && strlength(string(user_name)) > 0
        u_str = char(user_name);
        group_base_names{igroup} = u_str;
        parts = strsplit(u_str, {'\n', ', ', ','});
        parts = strtrim(parts);
        parts = parts(~cellfun(@isempty, parts));
        group_multiline_names{igroup} = strjoin(parts, sprintf('\n'));
    else
        % Auto-generate group label from spec
        this_spec = raw_specs{igroup};
        name_parts = {};
        for icond = 1:length(this_spec)
            cond_pair = this_spec{icond};
            col_k = cond_pair{1};
            val_k = cond_pair{2};
            
            val_str = strjoin(string(val_k), '/');
            if strcmpi(col_k, 'type')
                name_parts{end+1} = char(val_str); %#ok<AGROW>
            else
                name_parts{end+1} = sprintf('%s=%s', col_k, val_str); %#ok<AGROW>
            end
        end
        group_base_names{igroup}      = strjoin(name_parts, ', ');
        group_multiline_names{igroup} = strjoin(name_parts, sprintf('\n'));
    end
end

%% 3. Color Palette Assignment
if ischar(op.hist_colors) || isstring(op.hist_colors)
    default_cmap = feval(char(op.hist_colors), ngroups);
else
    default_cmap = op.hist_colors;
end

group_colors_final = zeros(ngroups, 3);
for igroup = 1:ngroups
    this_c = raw_colors{igroup};
    if iscell(this_c) && ~isempty(this_c)
        this_c = this_c{1};
    end
    
    if ~isempty(this_c)
        if isnumeric(this_c) && numel(this_c) == 3
            group_colors_final(igroup, :) = this_c(:)';
        elseif ischar(this_c) || isstring(this_c)
            switch lower(char(this_c))
                case {'r','red'},     group_colors_final(igroup,:) = [1 0 0];
                case {'g','green'},   group_colors_final(igroup,:) = [0 0.8 0];
                case {'b','blue'},    group_colors_final(igroup,:) = [0 0 1];
                case {'k','black'},   group_colors_final(igroup,:) = [1 0 1];
                case {'m','magenta'}, group_colors_final(igroup,:) = [1 0 1];
                case {'c','cyan'},    group_colors_final(igroup,:) = [0 1 1];
                case {'y','yellow'},  group_colors_final(igroup,:) = [0.9 0.8 0];
                otherwise,            group_colors_final(igroup,:) = default_cmap(mod(igroup-1, size(default_cmap,1))+1, :);
            end
        else
            group_colors_final(igroup, :) = default_cmap(mod(igroup-1, size(default_cmap,1))+1, :);
        end
    else
        group_colors_final(igroup, :) = default_cmap(mod(igroup-1, size(default_cmap,1))+1, :);
    end
end

%% 4. Data Extraction Across Subjects
nsubs = height(subs);

group_name_col   = group_base_names;
group_spec_col   = raw_specs;
group_color_col  = num2cell(group_colors_final, 2);
n_events_col     = zeros(ngroups, 1);
mean_col         = zeros(ngroups, 1);
std_col          = zeros(ngroups, 1);
sem_col          = zeros(ngroups, 1);
median_col       = zeros(ngroups, 1);
values_cell      = cell(ngroups, 1);
sub_inds_cell    = cell(ngroups, 1);
row_inds_cell    = cell(ngroups, 1);

for igroup = 1:ngroups
    this_spec = raw_specs{igroup};
    
    grp_vals = [];
    grp_subs = [];
    grp_rows = [];
    
    for isub = 1:nsubs
        ev_tbl = subs.(varname){isub};
        if isempty(ev_tbl) || ~istable(ev_tbl) || ~ismember(var_plot, ev_tbl.Properties.VariableNames)
            continue;
        end
        
        % Multi-column & multi-value filter mask
        evt_mask = true(height(ev_tbl), 1);
        for icond = 1:length(this_spec)
            col_k = this_spec{icond}{1};
            val_k = this_spec{icond}{2};
            
            if ismember(col_k, ev_tbl.Properties.VariableNames)
                col_vals = ev_tbl.(col_k);
                if isnumeric(col_vals)
                    if iscell(val_k)
                        val_vec = cell2mat(val_k);
                    else
                        val_vec = val_k;
                    end
                    evt_mask = evt_mask & ismember(col_vals, val_vec);
                else
                    evt_mask = evt_mask & ismember(string(col_vals), string(val_k));
                end
            else
                evt_mask = false(height(ev_tbl), 1);
                break;
            end
        end
        
        matching_row_indices = find(evt_mask);
        if ~isempty(matching_row_indices)
            extracted_vals = ev_tbl{matching_row_indices, var_plot};
            extracted_vals = extracted_vals(:);
            
            grp_vals = [grp_vals; extracted_vals]; %#ok<AGROW>
            grp_subs = [grp_subs; repmat(isub, length(extracted_vals), 1)]; %#ok<AGROW>
            grp_rows = [grp_rows; matching_row_indices(:)]; %#ok<AGROW>
        end
    end
    
    n_evts = length(grp_vals);
    n_events_col(igroup) = n_evts;
    values_cell{igroup}   = grp_vals;
    sub_inds_cell{igroup} = grp_subs;
    row_inds_cell{igroup} = grp_rows;
    
    if n_evts > 0
        mean_col(igroup)   = nanmean(grp_vals);
        std_col(igroup)    = nanstd(grp_vals);
        sem_col(igroup)    = nanstd(grp_vals) / sqrt(sum(~isnan(grp_vals)));
        median_col(igroup) = nanmedian(grp_vals);
    else
        mean_col(igroup)   = NaN;
        std_col(igroup)    = NaN;
        sem_col(igroup)    = NaN;
        median_col(igroup) = NaN;
    end
end

hist_stats = table(group_name_col, group_spec_col, group_color_col, ...
    n_events_col, mean_col, std_col, sem_col, median_col, ...
    values_cell, sub_inds_cell, row_inds_cell, ...
    'VariableNames', {'name', 'spec', 'color', 'n_events', 'mean', 'std', 'sem', 'median', 'values', 'sub_inds', 'row_inds'});

%% 5. Perform ANOVA (if requested)
anova_stats = struct();
if op.do_anova
    all_vals_combined = [];
    group_labels_combined = {};
    
    for igroup = 1:ngroups
        vals = values_cell{igroup};
        if ~isempty(vals)
            valid_vals = vals(~isnan(vals));
            all_vals_combined = [all_vals_combined; valid_vals(:)]; %#ok<AGROW>
            group_labels_combined = [group_labels_combined; repmat(group_base_names(igroup), length(valid_vals), 1)]; %#ok<AGROW>
        end
    end
    
    if ~isempty(all_vals_combined) && length(unique(group_labels_combined)) > 1
        fprintf('\n=======================================================================\n');
        fprintf(' ONE-WAY ANOVA: Variable "%s" across %d Groups\n', var_plot, ngroups);
        fprintf('=======================================================================\n');
        
        [p_val, tbl_anova, stats_struct] = anova1(all_vals_combined, group_labels_combined, 'off');
        
        anova_stats.p_value = p_val;
        anova_stats.anova_table = tbl_anova;
        anova_stats.stats = stats_struct;
        
        f_stat   = tbl_anova{2, 5};
        df_group = tbl_anova{2, 3};
        df_error = tbl_anova{3, 3};
        
        fprintf('  F(%d, %d) = %.4f,  p-value = %.4e\n\n', df_group, df_error, f_stat, p_val);
        for ig = 1:ngroups
            fprintf('  - Group %d [%s]: n = %d, mean = %.4f, std = %.4f, sem = %.4f\n', ...
                ig, group_base_names{ig}, n_events_col(ig), mean_col(ig), std_col(ig), sem_col(ig));
        end
        fprintf('=======================================================================\n\n');
    else
        fprintf('\n[ANOVA Skipped]: Insufficient groups with data for variable "%s".\n\n', var_plot);
    end
end

%% 6. Render Overlaid Histogram Plot (if show_histogram is true)
if op.show_histogram
    if op.newfig
        figure('Color', 'w', 'WindowState', 'maximized');
    end

    tiledlayout(1, 1, 'Padding', 'none', 'TileSpacing', 'tight');
    hax_hist = nexttile;
    hold(hax_hist, 'on');

    hist_kwargs = {'Normalization', op.normalization, 'FaceAlpha', op.face_alpha, 'EdgeColor', op.edge_color};
    if ~isempty(op.nbins)
        hist_kwargs = [hist_kwargs, {'NumBins', op.nbins}];
    elseif ~isempty(op.bin_width)
        hist_kwargs = [hist_kwargs, {'BinWidth', op.bin_width}];
    end

    max_hist_height = 0;
    for igroup = 1:ngroups
        vals = values_cell{igroup};
        vals = vals(~isnan(vals));
        this_color = group_colors_final(igroup, :);
        disp_label = sprintf('%s (n=%d)', group_base_names{igroup}, n_events_col(igroup));
        
        if ~isempty(vals)
            h_bar = histogram(hax_hist, vals, hist_kwargs{:}, ...
                'FaceColor', this_color, 'DisplayName', disp_label);
            
            if ~isempty(h_bar.Values)
                max_hist_height = max(max_hist_height, max(h_bar.Values));
            end
        else
            plot(hax_hist, NaN, NaN, 'Color', this_color, 'LineWidth', 2, 'DisplayName', disp_label);
        end
    end

    box(hax_hist, 'off');
    xlabel(hax_hist, strrep(var_plot, '_', ' '), 'FontSize', 11, 'FontWeight', 'bold', 'Interpreter', 'none');

    switch lower(op.normalization)
        case 'probability',  y_lbl = 'Probability';
        case 'count',        y_lbl = 'Event Count';
        case 'pdf',          y_lbl = 'Probability Density';
        case 'countdensity', y_lbl = 'Count Density';
        case 'cdf',          y_lbl = 'Cumulative Probability';
        otherwise,           y_lbl = op.normalization;
    end
    ylabel(hax_hist, y_lbl, 'FontSize', 11, 'FontWeight', 'bold');

    title_str = sprintf('Overlaid Histogram: %s (Target: %s)', strrep(var_plot, '_', ' '), varname);
    title(hax_hist, title_str, 'FontSize', 12, 'FontWeight', 'bold', 'Interpreter', 'none');

    if max_hist_height > 0
        ylim(hax_hist, [0, max_hist_height * 1.30]);
    end

    h_leg = legend(hax_hist, 'Location', 'northwest', 'Interpreter', 'none', 'FontSize', 9, 'Box', 'on');
    title(h_leg, 'Event Groups', 'FontSize', 9.5, 'FontWeight', 'bold');

    hold(hax_hist, 'off');
end

%% 7. Render Bar Plot with Significance Brackets (if show_barplot is true)
if op.show_barplot
    if op.newfig
        figure('Color', 'w', 'WindowState', 'maximized');
    end
    
    hax_bar = axes();
    hold(hax_bar, 'on');
    
    % Lift bottom margin of axes to guarantee room for multi-line labels
    set(hax_bar, 'Units', 'normalized');
    pos = hax_bar.Position;
    pos(2) = 0.18; % Bottom margin reserved for multi-line X labels
    pos(4) = 0.76; % Height
    hax_bar.Position = pos;
    
    % Plot individual colored bar per group with thicker borders
    for igroup = 1:ngroups
        this_color = group_colors_final(igroup, :);
        this_mean  = mean_col(igroup);
        
        if ~isnan(this_mean)
            bar(hax_bar, igroup, this_mean, 0.55, ...
                'FaceColor', this_color, 'EdgeColor', 'k', ...
                'LineWidth', op.bar_linewidth, 'HandleVisibility', 'off');
        end
    end
    
    % Overlay thicker SEM error bars
    valid_mask = ~isnan(mean_col);
    if any(valid_mask)
        errorbar(hax_bar, find(valid_mask), mean_col(valid_mask), sem_col(valid_mask), ...
            'k.', 'LineWidth', op.errorbar_linewidth, 'CapSize', 10, 'HandleVisibility', 'off');
    end
    
    % Format Axes (no title, no X-label, empty tick labels)
    box(hax_bar, 'off');
    set(hax_bar, 'XTick', 1:ngroups, 'XTickLabel', {}); 
    xlim(hax_bar, [0.4, ngroups + 0.6]);
    
    ylabel(hax_bar, strrep(var_plot, '_', ' '), 'FontSize', 12, 'FontWeight', 'bold', 'Interpreter', 'none');
    
    % Perform Pairwise Comparisons
    y_peaks = mean_col + sem_col;
    y_peaks(isnan(y_peaks)) = 0;
    
    y_max_base = max(y_peaks);
    min_y_val  = min([0; mean_col - sem_col]);
    y_span     = y_max_base - min_y_val;
    if y_span <= 0, y_span = 1; end
    
    y_step = 0.10 * y_span;
    pairwise_results = struct();
    
    for i = 1:ngroups
        for j = (i+1):ngroups
            vals_i = values_cell{i};
            vals_j = values_cell{j};
            
            vals_i = vals_i(~isnan(vals_i));
            vals_j = vals_j(~isnan(vals_j));
            
            if length(vals_i) >= 2 && length(vals_j) >= 2
                [~, p_ij] = ttest2(vals_i, vals_j);
            elseif ~isempty(vals_i) && ~isempty(vals_j)
                p_ij = NaN;
            else
                continue;
            end
            
            pair_label = sprintf('%s_vs_%s', group_base_names{i}, group_base_names{j});
            pairwise_results.(matlab.lang.makeValidName(pair_label)) = p_ij;
            
            % Draw significance brackets only if toggled on
            if op.bar_show_label_pairwise_significance
                current_max_y = max(y_peaks(i:j));
                y_bracket = current_max_y + y_step;
                y_tick = y_bracket - 0.25 * y_step;
                
                % Draw bracket line
                plot(hax_bar, [i, i, j, j], [y_tick, y_bracket, y_bracket, y_tick], ...
                    '-k', 'LineWidth', 1.2, 'HandleVisibility', 'off');
                
                % Significance stars & p-value string
                if p_ij < 0.001
                    p_text = sprintf('*** (p=%.1e)', p_ij);
                elseif p_ij < 0.01
                    p_text = sprintf('** (p=%.3f)', p_ij);
                elseif p_ij < 0.05
                    p_text = sprintf('* (p=%.3f)', p_ij);
                elseif isnan(p_ij)
                    p_text = 'N/A';
                else
                    p_text = sprintf('ns (p=%.3f)', p_ij);
                end
                
                % Text label above bracket
                text(hax_bar, (i + j)/2, y_bracket + 0.10 * y_step, p_text, ...
                    'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', ...
                    'FontSize', 8.5, 'FontWeight', 'bold', 'Interpreter', 'none');
                
                % Update peak height in span [i, j] for clean stacking
                y_peaks(i:j) = y_bracket + 0.50 * y_step;
            end
        end
    end
    
    anova_stats.pairwise_ttest = pairwise_results;
    
    % Set final Y-limits
    if op.bar_show_label_pairwise_significance
        ylim(hax_bar, [min_y_val - 0.05 * y_span, max(y_peaks) + y_step]);
    else
        ylim(hax_bar, [min_y_val - 0.05 * y_span, y_max_base + 0.15 * y_span]);
    end
    
    % Render multi-line text labels below X-axis using data coordinates
    y_axis_baseline = hax_bar.YLim(1);
    y_label_pos = y_axis_baseline - 0.02 * (hax_bar.YLim(2) - hax_bar.YLim(1));
    
    for igroup = 1:ngroups
        text(hax_bar, igroup, y_label_pos, group_multiline_names{igroup}, ...
            'HorizontalAlignment', 'center', ...
            'VerticalAlignment', 'top', ...
            'FontSize', op.xtick_fontsize, ...
            'Interpreter', 'none');
    end
    
    hold(hax_bar, 'off');
end

op_out = op;

end

%% Helper Subfunction
function field_default(s_name, f, v)
    if ischar(s_name) || isstring(s_name)
        s_val = evalin('caller', s_name);
        if ~isfield(s_val, f)
            s_val.(f) = v;
            assignin('caller', s_name, s_val);
        end
    end
end