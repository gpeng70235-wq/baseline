function files = save_figure_pair(fig, output_root, base_name)
%SAVE_FIGURE_PAIR Save one final figure as PNG and editable MATLAB FIG.
png_dir = fullfile(output_root, 'images', 'png');
fig_dir = fullfile(output_root, 'images', 'fig');
if ~exist(png_dir, 'dir'), mkdir(png_dir); end
if ~exist(fig_dir, 'dir'), mkdir(fig_dir); end
files.png = fullfile(png_dir, [base_name '.png']);
files.fig = fullfile(fig_dir, [base_name '.fig']);
exportgraphics(fig, files.png, 'Resolution', 180);
savefig(fig, files.fig);
end
